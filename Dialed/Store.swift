import SwiftData

/// Where habits and answers are kept: on this iPhone, and also in the user's private iCloud
/// database while iCloud sync is on in Settings. It is off until the user turns it on.
enum Store {
    /// The UserDefaults key of the iCloud sync switch. It is kept per device.
    static let syncKey = "iCloudSync"
    static let cloudContainer = "iCloud.com.mosattler.Daymark"

    /// Both settings open the same store file, so switching never loses what is on the phone.
    /// Turning sync on uploads it. Turning it off stops syncing and leaves the copy in iCloud.
    static func container(sync: Bool) throws -> ModelContainer {
        try ModelContainer(
            for: Habit.self, Entry.self,
            configurations: ModelConfiguration(cloudKitDatabase: sync ? .private(cloudContainer) : .none)
        )
    }
}
