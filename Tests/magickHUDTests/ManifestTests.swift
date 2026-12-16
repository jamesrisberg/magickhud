import Foundation
import HUDKit
@testable import magickHUD
import XCTest

/// The shipped machud.json, settings.json and Info.plist are what MacHUD reads without launching
/// magickHUD; keep them valid and in step with the code.
final class ManifestTests: XCTestCase {
    private var resources: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/magickHUD/Resources")
    }

    private func manifest() throws -> HUDManifest {
        try HUDManifest.decode(Data(contentsOf: resources.appendingPathComponent(HUDManifest.fileName)))
    }

    func testManifestDecodes() throws {
        let manifest = try manifest()
        XCTAssertEqual(manifest.id, "xyz.machud.magickhud")
        XCTAssertEqual(manifest.name, "magickHUD")
        XCTAssertEqual(manifest.socket, "magickhud")
        let panel = try XCTUnwrap(manifest.panel(id: "tools"))
        XCTAssertEqual(panel.kind, .hover)
        XCTAssertEqual(panel.capabilities, ["acceptsFileDrop"])
        XCTAssertEqual(panel.order, 4, "MacHUD's dock: Scratch 1, Stash 2, ffmpegHUD 3, then magickHUD")
        XCTAssertEqual(panel.compactSize, HUDSize(width: 44, height: 44))
        for verb in ["show", "hide", "toggle", "drop", "run", "jobs"] {
            XCTAssertTrue(panel.verbs.contains(verb), verb)
        }
        let schema = try XCTUnwrap(panel.settingsSchema)
        let decoded = try HUDSettingsSchema.decode(Data(contentsOf: resources.appendingPathComponent(schema)))
        XCTAssertEqual(Set(decoded.settings.map(\.key)),
                       ["output.policy", "output.subfolder", "output.folder", "output.suffix", "quality.default", "magick.path"])
    }

    @MainActor
    func testBuiltinManifestMirrorsTheFile() throws {
        XCTAssertEqual(ControlHost.builtinManifest, try manifest())
    }

    /// Every command is valid (HUDKit's rules: ids, one panel or action, an action listed in a
    /// panel's `verbs`, hotkeys) and names an action `performAction` handles. Static on purpose:
    /// a test never runs a command, since a real one may act on the user's Mac.
    @MainActor
    func testCommandsAreValidAndHandled() throws {
        let manifest = try manifest()
        try manifest.validate()
        XCTAssertEqual(manifest.usableCommands.count, manifest.commands.count)
        XCTAssertFalse(manifest.commands.isEmpty)
        for command in manifest.commands {
            if let action = command.action {
                XCTAssertTrue(ControlHost.actions.contains(action), "command \(command.id): performAction does not handle \(action)")
            }
        }
        let toggle = try XCTUnwrap(manifest.command(id: "toggle"))
        XCTAssertEqual(toggle.panel, ControlHost.panelID)
        XCTAssertEqual(toggle.hotkey?.canonical, HUDHotKey(key: "i", modifiers: ["control", "option"]).canonical)
        let cancelAll = try XCTUnwrap(manifest.command(id: "cancel-all"))
        XCTAssertEqual(cancelAll.action, "cancel")
        XCTAssertTrue(cancelAll.confirm)
        XCTAssertNil(cancelAll.hotkey)
        let clear = try XCTUnwrap(manifest.command(id: "clear"))
        XCTAssertEqual(clear.action, "clear")
        XCTAssertFalse(clear.confirm)
    }

    func testInfoPlist() throws {
        let data = try Data(contentsOf: resources.appendingPathComponent("Info.plist"))
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        XCTAssertEqual(plist["CFBundleIdentifier"] as? String, "xyz.machud.magickhud")
        XCTAssertEqual(plist["CFBundleExecutable"] as? String, "magickHUD")
        XCTAssertEqual(plist["LSUIElement"] as? Bool, true)
        XCTAssertNotNil(plist["NSHumanReadableCopyright"])
    }
}
