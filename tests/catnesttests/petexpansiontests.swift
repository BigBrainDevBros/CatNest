import XCTest
@testable import CatNestLib

final class PetExpansionTests: XCTestCase {
    func testAdultCatCutenessAndStageDifferentiation() {
        let kitten = LifeStage.kitten.dims
        let young = LifeStage.young.dims
        let adult = LifeStage.adult.dims

        XCTAssertLessThan(kitten.bodyW, young.bodyW)
        XCTAssertLessThan(young.bodyW, adult.bodyW)
        XCTAssertLessThan(kitten.tailLen, young.tailLen)
        XCTAssertLessThan(young.tailLen, adult.tailLen)

        // Grown cats preserve adorable paws and gain a rounder plush head
        XCTAssertTrue(adult.paws)
        XCTAssertGreaterThan(adult.headH, young.headH)
        XCTAssertGreaterThan(adult.bodyH, young.bodyH)

        let artist = CatArtist(coat: Coat(base: .orange, tabby: true, whiteSpotting: 0.2), dims: adult)
        for pose in [Pose.stand, .sit, .headTilt, .snuggle, .happyBounce] {
            let grid = artist.draw(SpriteKey(pose: pose, frame: 1))
            XCTAssertNotNil(grid.boundingBox, "Adult pose \(pose) should render pixels")
        }
    }

    func testAllDogPosesAndBreedsRenderCleanly() {
        for breed in DogBreed.allCases {
            for pose in DogPose.allCases {
                let grid = DogArtist.draw(DogKey(pose: pose, frame: 1), breed: breed)
                XCTAssertNotNil(grid.boundingBox, "\(breed) pose \(pose) should render pixels")
            }
        }
    }

    func testDogNeedsTraitsTricksAndEmotionEngine() {
        var needs = DogNeeds()
        let energetic: Set<DogTrait> = [.energetic, .foodie]
        for _ in 0..<600 {
            needs.tick(dt: 10.0, pace: .active, traits: energetic)
        }
        XCTAssertGreaterThanOrEqual(needs.fullness, 0.1)
        XCTAssertGreaterThanOrEqual(needs.hygiene, 0.15)
        XCTAssertGreaterThanOrEqual(needs.play, 0.1)
        XCTAssertGreaterThanOrEqual(needs.energy, 0.05)

        let tiredEval = DogEmotionEngine.evaluate(
            needs: DogNeeds(energy: 0.15),
            mood: 0.7,
            traits: [.goofy],
            hour: 15
        )
        XCTAssertEqual(tiredEval.emotion, .drowsy)
        XCTAssertGreaterThan(tiredEval.bias.rest, 1.5)

        let playfulEval = DogEmotionEngine.evaluate(
            needs: DogNeeds(energy: 0.9, play: 0.2, walkNeed: 0.8),
            mood: 0.8,
            traits: [.energetic],
            hour: 10
        )
        XCTAssertEqual(playfulEval.emotion, .playful)
        XCTAssertGreaterThan(playfulEval.bias.play, 1.5)

        // Care actions restore needs
        var care = DogNeeds(fullness: 0.2, energy: 0.5, hygiene: 0.2, play: 0.2, walkNeed: 0.9)
        care.feedTreat()
        care.brushCoat()
        care.playSession()
        care.finishWalk(fraction: 1.0, completed: true, fetches: 2)
        XCTAssertGreaterThan(care.fullness, 0.5)
        XCTAssertGreaterThan(care.hygiene, 0.6)
        XCTAssertEqual(care.walkNeed, 0.0)

        // Trick learning progression by bond
        XCTAssertEqual(DogEmotionEngine.nextLearnableTrick(bond: 0, learned: []), .sit)
        XCTAssertEqual(DogEmotionEngine.nextLearnableTrick(bond: 10, learned: [.sit]), .paw)
        XCTAssertNil(DogEmotionEngine.nextLearnableTrick(bond: 10, learned: [.sit, .paw]))
        XCTAssertEqual(DogEmotionEngine.nextLearnableTrick(bond: 60, learned: [.sit, .paw, .spin, .playBow]), .rollOver)
    }

    func testLegacyDogRecordDecodingPreservesProgress() throws {
        let legacyJSON = """
        {
            "id": "11111111-1111-1111-1111-111111111111",
            "name": "Mochi",
            "look": { "breed": "shiba", "color": 0 },
            "walkNeed": 0.45,
            "mood": 0.82,
            "bond": 24.0,
            "walks": 6
        }
        """
        let data = try XCTUnwrap(legacyJSON.data(using: .utf8))
        let record = try JSONDecoder().decode(DogRecord.self, from: data)
        XCTAssertEqual(record.name, "Mochi")
        XCTAssertEqual(record.walks, 6)
        XCTAssertEqual(record.bond, 24.0)
        XCTAssertEqual(record.needs?.walkNeed ?? -1, 0.45, accuracy: 0.001)
    }

    func testSpontaneousPetSocialPlannerWeightsAndAntiRepetition() {
        let closeWeights = PetSocialPlanner.weights(
            pair: .dogCat,
            affinity: 0.65,
            catTraitsB: [.clingy],
            dogTraitsA: [.gentle],
            energyA: 0.3,
            energyB: 0.3
        )
        let cuddleClose = closeWeights.first { $0.1 == .crossCuddle }?.0 ?? 0

        let strangerWeights = PetSocialPlanner.weights(
            pair: .dogCat,
            affinity: 0.0,
            catTraitsB: [.timid],
            dogTraitsA: [.energetic],
            energyA: 0.85,
            energyB: 0.85
        )
        let cuddleStranger = strangerWeights.first { $0.1 == .crossCuddle }?.0 ?? 0
        XCTAssertGreaterThan(cuddleClose, cuddleStranger)

        // Anti-repetition decay reduces weight of the most recent interaction
        let baseDogDog = PetSocialPlanner.weights(pair: .dogDog, affinity: 0.3, dogTraitsA: [.goofy], dogTraitsB: [.energetic])
        let repeatDogDog = PetSocialPlanner.weights(
            pair: .dogDog,
            affinity: 0.3,
            dogTraitsA: [.goofy],
            dogTraitsB: [.energetic],
            recentKind: .packPlayBow
        )
        let baseBow = baseDogDog.first { $0.1 == .packPlayBow }?.0 ?? 0
        let repeatBow = repeatDogDog.first { $0.1 == .packPlayBow }?.0 ?? 0
        XCTAssertLessThan(repeatBow, baseBow)

        for kind in SocialInteractionKind.allCases {
            XCTAssertGreaterThan(kind.affinityDelta, 0)
            XCTAssertGreaterThan(kind.duration, 0)
            XCTAssertFalse(kind.diaryText(first: "Mochi", second: "Biscuit").isEmpty)
        }
    }

    func testNewBadgesAndWishes() {
        for badge in [BadgeID.crossSpeciesPals, .trickMaster, .fluffyPup, .packLeader] {
            XCTAssertFalse(badge.title.isEmpty)
            XCTAssertGreaterThan(badge.rewardFish, 0)
        }
        XCTAssertTrue(WishKind.allCases.contains(.pamperPet))
        let wishes = DailyWishPlanner.wishes(forDay: "2026-12-08")
        XCTAssertEqual(wishes.count, 2)
    }
}
