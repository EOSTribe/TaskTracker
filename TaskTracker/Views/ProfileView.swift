import SwiftUI

/// Name field with system AutoFill (suggests the name from the user's own contact card,
/// i.e. "My Card" in iOS Settings) plus language choice.
struct NameField: View {
    @Binding var name: String
    var body: some View {
        TextField(L("Your name"), text: $name)
            .textContentType(.givenName)
            .textInputAutocapitalization(.words)
            .autocorrectionDisabled()
            .submitLabel(.done)
    }
}

struct LanguagePicker: View {
    @Environment(TaskStore.self) private var store
    var body: some View {
        Picker(L("Language"), selection: Binding(get: { store.profile.language }, set: { store.setLanguage($0) })) {
            Text(L("System")).tag(AppLanguage.system)
            Text("English").tag(AppLanguage.en)
            Text("Русский").tag(AppLanguage.ru)
        }
        .pickerStyle(.segmented)
    }
}

/// Round profile picture chosen by gender.
struct AvatarView: View {
    let gender: Gender
    var size: CGFloat = 52

    var body: some View {
        Image(gender.avatar)
            .resizable()
            .scaledToFill()
            .scaleEffect(1.06)   // trims the white margin around the round artwork
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().stroke(Color.cardBorder, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

struct GenderPicker: View {
    @Environment(TaskStore.self) private var store
    var body: some View {
        Picker(L("Gender"), selection: Binding(get: { store.profile.gender }, set: { store.setGender($0) })) {
            ForEach(Gender.allCases) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
    }
}

struct ProfileView: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    private var notifications: NotificationManager { NotificationManager.shared }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        AvatarView(gender: store.profile.gender, size: 96)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }

                Section {
                    NameField(name: $name)
                } header: {
                    Text(L("Name"))
                } footer: {
                    Text(L("Tip: tap your name in the suggestion bar above the keyboard to fill it in from your iPhone contact card."))
                }

                Section(L("Gender")) {
                    GenderPicker()
                }

                Section(L("Language")) {
                    LanguagePicker()
                }

                Section {
                    HStack {
                        Label(L("Notifications"), systemImage: "bell")
                        Spacer()
                        Text(notifications.isAllowed ? L("On") : L("Off"))
                            .foregroundStyle(Color.inkSecondary)
                    }
                    if notifications.authorization == .notDetermined {
                        Button(L("Allow notifications")) {
                            Task { await notifications.requestAuthorization() }
                        }
                    } else if !notifications.isAllowed {
                        Button(L("Open Settings")) { notifications.openSystemSettings() }
                    }
                } header: {
                    Text(L("Reminders"))
                }

                Section {
                    Label(L("All data is stored only on this device. No account or internet needed."),
                          systemImage: "lock.iphone")
                        .font(.footnote)
                        .foregroundStyle(Color.inkSecondary)
                }
            }
            .navigationTitle(L("Profile"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Done")) { dismiss() }
                }
            }
            .onAppear { name = store.profile.name }
            .onChange(of: name) { _, new in store.setName(new.trimmingCharacters(in: .whitespaces)) }
            .task { await notifications.refreshAuthorization() }
        }
    }
}

struct OnboardingView: View {
    @Environment(TaskStore.self) private var store
    @State private var name = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "sparkles")
                .font(.system(size: 64, weight: .light))
                .foregroundStyle(Color.lavender)
            VStack(spacing: 8) {
                Text(L("Habits tracker"))
                    .font(.system(size: 38, weight: .regular, design: .serif))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color.ink)
                Text(L("Build habits, plan your to-dos and keep your streak."))
                    .font(.body)
                    .foregroundStyle(Color.inkSecondary)
                    .multilineTextAlignment(.center)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(L("What should we call you?"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                NameField(name: $name)
                    .focused($focused)
                    .padding(14)
                    .background(Color.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                Text(L("Optional. Your name from the iPhone contact card appears above the keyboard."))
                    .font(.caption)
                    .foregroundStyle(Color.inkSecondary)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(L("Gender")).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                GenderPicker()
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(L("Language")).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                LanguagePicker()
            }
            Spacer()
            Button {
                store.setName(name.trimmingCharacters(in: .whitespaces))
                store.finishOnboarding()
            } label: {
                Text(L("Get started"))
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(Color.ink)
        }
        .padding(24)
        .background(Color.appBackground)
        .onSubmit { focused = false }
    }
}
