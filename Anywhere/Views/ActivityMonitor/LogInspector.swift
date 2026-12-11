//
//  LogInspector.swift
//  Anywhere
//
//  Created by NodePassProject on 12/10/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct LogInspector: View {
    let row: LogRow?

    var body: some View {
        if let row {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: row.level.iconName)
                                .foregroundStyle(row.level.color)
                            Text(row.level.title)
                            Spacer()
                            Text(row.timestamp, format: .dateTime.hour().minute().second())
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        if !row.layer.isEmpty {
                            TagBadge(text: row.layer, color: row.level.color)
                        }
                        Text(row.headline)
                            .font(.system(size: 12).monospaced())
                            .textSelection(.enabled)
                    }
                }
                if row.stack.isEmpty {
                    Section {
                        LabeledContent("Category", value: row.scope)
                        if !row.subject.isEmpty {
                            LabeledContent("Subject", value: row.subject)
                        }
                    }
                } else {
                    Section("Stack Trace") {
                        ForEach(Array(row.stack.enumerated()), id: \.offset) { _, frame in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    TagBadge(text: frame.layer.rawValue, color: .gray)
                                    Text(frame.operation)
                                        .font(.system(size: 12).monospaced())
                                }
                                if let subject = frame.subject {
                                    Text(subject)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .textSelection(.enabled)
                                }
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)
        } else {
            Text("No Selection")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
