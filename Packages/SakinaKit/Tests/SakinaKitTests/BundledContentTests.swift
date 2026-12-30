import CryptoKit
import Foundation
@testable import SakinaKit
import Testing

struct BundledContentTests {
    @Test(arguments: [
        ("adhkar", "110e2173082d7409b44c32f50edab09fbab668d457296fb7794b15b42babe118"),
        ("quran-pages", "68feca149095f2d4b68962a3f59e2a198acb47d0612968f178229f52cba0c297"),
        ("recitations", "8bf691b3625c46954091b5826bb28fe695371f04c49d8cf39e4ff990cdf97f72"),
        ("stations", "b9a4599f3fe8fd210c412df3967350426435a4b89a9052b9134b6f78c3d1582b"),
    ])
    func theContentChangesOnlyThroughTheGeneratorAndANewReview(name: String, sha256: String) throws {
        let digest = SHA256.hash(data: try bundledJSON(name))
        #expect(digest.map { String(format: "%02x", $0) }.joined() == sha256)
    }

    @Test func theTimingsChangeOnlyThroughTheGeneratorToo() throws {
        var hash = SHA256()
        for reciter in Recitations.reciters {
            hash.update(data: try bundledJSON(Recitations.timingFile(of: reciter.id)))
        }
        #expect(
            hash.finalize().map { String(format: "%02x", $0) }.joined()
                == "c60c55ce4a641b8b5ebda983cb7931f6cb2a1ff7dcf01786fe5639263d896754"
        )
    }
}
