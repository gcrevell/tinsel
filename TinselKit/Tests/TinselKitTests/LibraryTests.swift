import Foundation
import Testing
import TinselKit

struct LibraryTests {
    let left = SavedLight(id: "aa", host: "10.0.0.21", name: "Left", ledCount: 400)
    let right = SavedLight(id: "bb", host: "10.0.0.22", name: "Right", ledCount: 400)
    let porch = SavedLight(id: "cc", host: "10.0.0.23", name: "Porch", ledCount: 200)

    var library: Library {
        var library = Library()
        for light in [left, right, porch] { library.add(light) }
        return library
    }

    @Test func keepsOneEntryForALightThatMoves() {
        var library = library
        var moved = right
        moved.host = "10.0.0.40"
        library.add(moved)
        #expect(library.lights.map(\.host) == ["10.0.0.21", "10.0.0.40", "10.0.0.23"])
    }

    @Test func namesALightByItsMACAddress() throws {
        let gestalt = try JSONDecoder().decode(Gestalt.self, from: Data(#"""
            {"device_name": "Tree", "number_of_led": 250, "led_profile": "RGBW", "mac": "98:cd:ac:00:11:22"}
            """#.utf8))
        #expect(SavedLight(host: "10.0.0.5", gestalt: gestalt)
            == SavedLight(id: "98:cd:ac:00:11:22", host: "10.0.0.5", name: "Tree", ledCount: 250, isRGBW: true))
    }

    @Test func movesALightFromItsOldGroup() throws {
        var library = library
        library.add(SavedLight(id: "dd", host: "10.0.0.24", name: "Window", ledCount: 250))
        try library.save(SavedGroup(name: "Tree", lightIDs: ["aa", "bb", "cc"]))
        try library.save(SavedGroup(name: " Porch and window ", lightIDs: ["cc", "dd"]))
        #expect(library.groups.map(\.name) == ["Tree", "Porch and window"])
        #expect(library.groups.map(\.lightIDs) == [["aa", "bb"], ["cc", "dd"]])
    }

    @Test func deletesAGroupLeftWithOneLightOrNone() throws {
        var library = library
        try library.save(SavedGroup(name: "Tree", lightIDs: ["aa", "bb"]))
        try library.save(SavedGroup(name: "All", lightIDs: ["aa", "bb", "cc"]))
        #expect(library.groups.map(\.name) == ["All"])
        try library.save(SavedGroup(name: "Porch and left", lightIDs: ["cc", "aa"]))
        #expect(library.groups.map(\.name) == ["Porch and left"])
    }

    @Test func updatesAGroupInPlace() throws {
        var library = library
        var group = SavedGroup(name: "Tree", lightIDs: ["aa", "bb"])
        try library.save(group)
        group.lightIDs.append("cc")
        try library.save(group)
        #expect(library.groups == [group])
    }

    @Test func keepsTheOrderOfAGroupsLightsWhenTheyChange() {
        var group = SavedGroup(name: "Tree", lightIDs: ["aa", "bb", "cc"])
        group.setLights(["cc", "dd", "aa"])
        #expect(group.lightIDs == ["aa", "cc", "dd"])
    }

    @Test func refusesAGroupItCantKeep() {
        var library = library
        #expect(throws: LightError("Give the group a name")) {
            try library.save(SavedGroup(name: "  ", lightIDs: ["aa", "bb"]))
        }
        #expect(throws: LightError("A group needs at least two lights")) {
            try library.save(SavedGroup(name: "Tree", lightIDs: ["aa"]))
        }
        #expect(throws: LightError("There's no light zz to put in the group. Add it first.")) {
            try library.save(SavedGroup(name: "Tree", lightIDs: ["aa", "zz"]))
        }
    }

    @Test func removingALightTakesItOutOfItsGroup() throws {
        var library = library
        try library.save(SavedGroup(name: "Tree", lightIDs: ["aa", "bb", "cc"]))
        library.removeLight("aa")
        #expect(library.lights.map(\.id) == ["bb", "cc"])
        #expect(library.groups.map(\.lightIDs) == [["bb", "cc"]])
        library.removeLight("bb")
        #expect(library.groups.isEmpty)
    }

    @Test func savesAndLoadsTheLibrary() throws {
        let file = LibraryFile(url: FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString).appending(path: "library.json"))
        #expect(try file.load() == Library())
        var library = library
        try library.save(SavedGroup(name: "Tree", lightIDs: ["aa", "bb"]))
        try file.save(library)
        #expect(try file.load() == library)
    }

    @Test func namesAFileItCantRead() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
        try Data("{".utf8).write(to: url)
        let error = #expect(throws: LightError.self) { try LibraryFile(url: url).load() }
        #expect(error?.message.contains(url.path) == true)
    }
}
