import Foundation
import Testing
import simd
@testable import TinselKit

struct ReconstructionTests {
    let tree = frontHalfTree(ledCount: 400)
    /// Three scans across the front of the tree, each from its own distance and height, with the phone held a little
    /// crooked.
    let arc = [
        standing(at: -25, distance: 2.4, height: 1.0, aim: SIMD3(0.1, 1.1, 0), roll: 2),
        standing(at: 5, distance: 2.8, height: 1.3, aim: SIMD3(-0.1, 0.9, 0.1), roll: -3),
        standing(at: 30, distance: 2.2, height: 0.9, aim: SIMD3(0, 1.0, -0.1), roll: 1),
    ]

    func rays(of tree: [SIMD3<Double>], _ shots: [Shot]) -> [[SIMD2<Double>?]] {
        var dice = Dice(state: 1)
        return shots.map { Mapping.droppingStrays(from: TinselKitTests.rays(of: tree, $0, dice: &dice), wires: [tree.count]) }
    }

    func misfit(of tree: [SIMD3<Double>], _ shots: [Shot]) throws -> (rms: Double, worst: Double, count: Int) {
        let found = try #require(try Mapping.reconstruction(of: rays(of: tree, shots)))
        return TinselKitTests.misfit(found.points, tree)
    }

    @Test func findsWhereOneScansCameraWasFromAnothers() throws {
        let views = rays(of: tree, arc.map { Shot(pose: $0, strays: 0.03) })
        let pairing = try #require(Mapping.pairings(of: views).first { ($0.first, $0.second) == (0, 2) })
        let turn = arc[2].rotation * arc[0].rotation.transpose
        let move = arc[2].translation - turn * arc[0].translation
        let off = pairing.pose.rotation * turn.transpose
        #expect(acos(min(1, (off[0][0] + off[1][1] + off[2][2] - 1) / 2)) < 5 * .pi / 180)
        #expect(acos(min(1, dot(pairing.pose.translation, normalize(move)))) < 5 * .pi / 180)
    }

    @Test func triangulatesTheFrontOfATree() throws {
        let found = try misfit(of: tree, arc.map { Shot(pose: $0) })
        #expect(found.rms < 0.01 && found.worst < 0.05)
        #expect(found.count > 300)
    }

    @Test func toleratesNoisyScans() throws {
        let found = try misfit(of: tree, arc.map { Shot(pose: $0, noise: 0.003) })
        #expect(found.rms < 0.02 && found.worst < 0.1)
    }

    @Test func toleratesStrays() throws {
        let found = try misfit(of: tree, arc.map { Shot(pose: $0, strays: 0.05) })
        #expect(found.rms < 0.01 && found.worst < 0.05)
    }

    @Test(arguments: [0.9, 1.1])
    func toleratesALensAFewPercentOff(by factor: Double) throws {
        let found = try misfit(of: tree, arc.map { Shot(pose: $0, focalLength: 0.75 * factor) })
        #expect(found.rms < 0.02)
    }

    @Test func placesScansThatShareLittleWithTheFirstTwo() throws {
        let whole = spiralTree(ledCount: 400)
        let found = try misfit(of: whole, [0.0, 90, 180, 270].map { Shot(pose: standing(at: $0, distance: 2.6, height: 1.1)) })
        #expect(found.rms < 0.01)
    }

    @Test func findsNoDepthInScansFromOneSpot() throws {
        let shots = [SIMD3(0.0, 1, 0), SIMD3(0.3, 1.2, 0)].map { Shot(pose: standing(at: 0, distance: 2.5, height: 1.1, aim: $0, roll: 4)) }
        #expect(try Mapping.reconstruction(of: rays(of: tree, shots)) == nil)
    }

    @Test func findsNoDepthInSomethingFlat() throws {
        let wall = (0..<400).map { led -> SIMD3<Double> in
            let (column, row) = (Double(led % 20), Double(led / 20))
            return SIMD3(column / 10 - 1, row / 10, 0.002 * sin(Double(led)))
        }
        let shots = [-20.0, 20].map { Shot(pose: standing(at: $0, distance: 2.5, height: 1.0), hidesFarSide: false) }
        #expect(try Mapping.reconstruction(of: rays(of: wall, shots)) == nil)
    }

    @Test(arguments: [0.01, nil])
    func turnsTheTreeUprightFacingTheFirstScan(downError: Double?) throws {
        let shots = arc.map { Shot(pose: $0, downError: downError) }
        let found = try #require(try Mapping.reconstruction(of: rays(of: tree, shots)))
        var dice = Dice(state: 2)
        let upright = Mapping.upright(found.points, poses: found.poses, downs: shots.map { down(from: $0, dice: &dice) })
        let pairs = zip(upright, tree).compactMap { u, t in u.map { ($0, t) } }
        let toFirst = arc[0].center - pairs.reduce(.zero) { $0 + $1.1 } / Double(pairs.count)
        let front = normalize(SIMD3(toFirst.x, 0, toFirst.z))
        let right = cross(SIMD3(0, 1, 0), front)
        #expect(correlation(pairs.map(\.0.y), pairs.map(\.1.y)) > 0.99)
        #expect(correlation(pairs.map(\.0.x), pairs.map { dot($0.1, right) }) > 0.99)
        #expect(correlation(pairs.map(\.0.z), pairs.map { dot($0.1, front) }) > 0.95)
    }
}
