//
//  mrconApp.swift
//  mrcon
//
//  Created by Rob Schmidt on 7/1/26.
//

import SwiftData
import SwiftUI

@main
struct mrconApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            ServerProfile.self
        ])
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false
        )

        do {
            return try ModelContainer(
                for: schema,
                configurations: [modelConfiguration]
            )
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
