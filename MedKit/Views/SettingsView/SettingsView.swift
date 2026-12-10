//
//  SettingsView.swift
//  MedKit
//
//  Created by Rishik Dev on 20/05/26.
//

import SwiftUI
import UserNotifications

struct SettingsView: View {
    @Environment(GlobalDataViewModel.self) private var globalDataViewModel
    @Environment(VitalsViewModel.self) private var vitalsViewModel
    
    private var applicationVersionNumber: String {
        return Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }

    private var applicationBuildNumber: String {
        return Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "Unknown"
    }

    var body: some View {
        NavigationStack {
            VStack {
                Form {
                    Section("Ingredients") {
                        if (globalDataViewModel.allIngredients.isEmpty) {
                            EmptyEntryView(text: "No Ingredients Added")
                        } else {
                            NavigationLink("All Ingredients") {
                                SettingsIngredientsListView()
                            }
                        }
                    }
                    
                    Section("Tags") {
                        if (globalDataViewModel.allTags.isEmpty) {
                            EmptyEntryView(text: "No Tags Added")
                        } else {
                            NavigationLink("All Tags") {
                                SettingsTagsListView()
                            }
                        }
                    }
                    
                    Section("Custom Fields") {
                        if (globalDataViewModel.allCustomFields.isEmpty) {
                            EmptyEntryView(text: "No Custom Fields Added")
                        } else {
                            NavigationLink("All Custom Fields") {
                                SettingsCustomFieldsListView()
                            }
                        }
                    }
                    
                    Section("Charts") {
                        if (vitalsViewModel.recordTypes.isEmpty) {
                            EmptyEntryView(text: "No Records Added")
                        } else {
                            NavigationLink("All Chart Records") {
                                SettingsChartRecordsListView()
                            }
                        }
                    }
                    
                    Section("Reset Application") {
                        NavigationLink("Reset Application") {
                            SettingsResetApplicationView()
                        }
                    }
                    
                    Section("Version") {
                        Text("\(applicationVersionNumber) (\(applicationBuildNumber))")
                    }
                }
            }
            .navigationTitle("Settings")
            .onAppear {
                globalDataViewModel.fetchAllData()
            }
            .alert(
                "Error",
                isPresented: Binding(
                    get: { globalDataViewModel.errorMessage != nil },
                    set: { if !$0 { globalDataViewModel.errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) {
                    globalDataViewModel.errorMessage = nil
                }
            } message: {
                if let errorMsg = globalDataViewModel.errorMessage {
                    Text(errorMsg)
                }
            }
        }
    }
}

#Preview {
    SettingsView()
        .environment(GlobalDataViewModel())
        .environment(VitalsViewModel())
}
