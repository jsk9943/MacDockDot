// Release-time consistency checks. Sparkle itself verifies the signed feed
// and the archive again on the user's Mac before installing.
import CryptoKit
import Foundation

func fail(_ reason: String) -> Never {
    FileHandle.standardError.write(Data(("배포 파일 검증 실패 · " + reason + "\n").utf8))
    exit(1)
}

guard CommandLine.arguments.count == 4 else { fail("Info.plist appcast.xml DMG") }
let files = CommandLine.arguments.dropFirst().map { URL(fileURLWithPath: $0) }
let info = try PropertyListSerialization.propertyList(from: Data(contentsOf: files[0]), format: nil)
guard let values = info as? [String: Any],
      let version = values["CFBundleShortVersionString"] as? String,
      let build = values["CFBundleVersion"] as? String,
      let identifier = values["CFBundleIdentifier"] as? String,
      let feed = values["SUFeedURL"] as? String,
      let encodedKey = values["SUPublicEDKey"] as? String,
      let key = Data(base64Encoded: encodedKey) else { fail("Info.plist") }
let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: key)
let xml = try XMLDocument(contentsOf: files[1], options: .nodeLoadExternalEntitiesNever)
func value(_ path: String) throws -> String {
    let nodes = try xml.nodes(forXPath: path)
    guard nodes.count == 1, let text = nodes.first?.stringValue else { fail(path) }
    return text
}
let channel = "/rss/channel"
let item = channel + "/item"
let enclosure = item + "/enclosure"
let archive = try Data(contentsOf: files[2], options: .mappedIfSafe)
let expectedURL = feed.replacingOccurrences(of: "/latest/download/appcast.xml",
                                          with: "/download/v\(version)/\(files[2].lastPathComponent)")
guard try value(channel + "/sparkle:bundleIdentifier") == identifier,
      try value(item + "/sparkle:version") == build,
      try value(item + "/sparkle:shortVersionString") == version,
      try value(enclosure + "/@url") == expectedURL,
      try value(enclosure + "/@length") == String(archive.count),
      let signature = Data(base64Encoded: try value(enclosure + "/@sparkle:edSignature")),
      publicKey.isValidSignature(signature, for: archive) else { fail("앱 버전, 다운로드 주소 또는 DMG 서명") }
print("업데이트 확인 완료 · v\(version) (\(build)) · \(files[2].lastPathComponent)")
