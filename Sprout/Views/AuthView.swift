import SwiftData
import SwiftUI

struct AuthView: View {
    @Bindable var store: SproutStore

    @State private var authMode: AuthMode = .signIn
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var resetSentMessage: String?

    @FocusState private var focusedField: Field?

    @State private var animateLogo = false
    @State private var showHeader = false
    @State private var showCard = false
    @State private var floatPhase = false
    @State private var logoPulse = false
    @State private var dragOffset: CGSize = .zero
    @State private var cardSwipeOffset: CGFloat = 0
    @State private var shakeTrigger = false

    @State private var activeHighlightIndex = 0
    @State private var tappedEmojiFeedback: String?
    @State private var selectedDemoChip: Int? = nil

    @Namespace private var modeNamespace

    enum AuthMode: String, CaseIterable, Identifiable {
        case signIn = "Sign In"
        case signUp = "Create Account"
        var id: String { rawValue }
    }

    enum Field: Hashable {
        case name, email, password
    }

    private struct FeatureHighlight: Identifiable {
        let id = UUID()
        let icon: String
        let title: String
        let subtitle: String
        let colorHex: String
        let samplePrompt: String
        let sampleResult: [String]
    }

    private let highlights: [FeatureHighlight] = [
        FeatureHighlight(
            icon: "camera.viewfinder",
            title: "Scan Kirana Parchi",
            subtitle: "Tap to preview how handwritten slips turn into items",
            colorHex: "#10B981",
            samplePrompt: "📸 Handwritten slip",
            sampleResult: ["🌾 Atta • 5 kg", "🫘 Toor Dal • 1 kg", "🧈 Ghee • 500 ml"]
        ),
        FeatureHighlight(
            icon: "waveform",
            title: "Hinglish Voice & Chat",
            subtitle: "Tap to preview \"2 kilo atta, 1 packet dahi\"",
            colorHex: "#F59E0B",
            samplePrompt: "🎙️ \"2 kilo atta, 1 dahi\"",
            sampleResult: ["🌾 Chakki Atta • 2 kg", "🥛 Fresh Dahi • 1 pack"]
        ),
        FeatureHighlight(
            icon: "icloud.fill",
            title: "Real-Time Cloud Sync",
            subtitle: "Tap to preview synced kitchen lists",
            colorHex: "#3B82F6",
            samplePrompt: "☁️ Synced across devices",
            sampleResult: ["🧺 Weekly Ration", "🥬 Sabzi Mandi", "🫖 Pantry Staples"]
        )
    ]

    private let emailDomains = ["@gmail.com", "@icloud.com", "@outlook.com"]
    private let householdOptions = [1, 2, 4, 6]

    private var isEmailValid: Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.contains("@") && trimmed.contains(".") && trimmed.count >= 5
    }

    private var showDomainSuggestions: Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        return focusedField == .email && !trimmed.isEmpty && !trimmed.contains("@")
    }

    private var passwordScore: Int {
        var score = 0
        if password.count >= 6 { score += 1 }
        if password.rangeOfCharacter(from: .decimalDigits) != nil { score += 1 }
        if password.rangeOfCharacter(from: .uppercaseLetters) != nil ||
            password.rangeOfCharacter(from: .symbols) != nil ||
            password.rangeOfCharacter(from: .punctuationCharacters) != nil {
            score += 1
        }
        return score
    }

    private var passwordStrengthLabel: (text: String, color: Color) {
        switch passwordScore {
        case 0, 1: return ("Weak", .orange)
        case 2: return ("Good", Color(hex: "#F59E0B"))
        default: return ("Strong", Color(hex: "#10B981"))
        }
    }

    private var formCompletionProgress: Double {
        let total = authMode == .signUp ? 3.0 : 2.0
        var done = 0.0
        if authMode == .signUp && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { done += 1 }
        if isEmailValid { done += 1 }
        if password.count >= 6 { done += 1 }
        return done / total
    }

    private var canSubmit: Bool {
        let passwordOK = password.count >= 6
        if authMode == .signUp {
            return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && isEmailValid && passwordOK
        }
        return isEmailValid && passwordOK
    }

    private var dynamicGreeting: String {
        if let tappedEmojiFeedback {
            return tappedEmojiFeedback
        }
        if focusedField == .password {
            return showPassword ? "👀 Peeking at your password" : "🙈 Password hidden safely"
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if authMode == .signUp && !trimmedName.isEmpty {
            return "Namaste, \(trimmedName)! 👋"
        }
        return "Swipe card to switch • Tap badges to preview"
    }

    var body: some View {
        ZStack {
            backgroundMesh

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    heroEmblem
                        .padding(.top, 14)

                    VStack(spacing: 6) {
                        Text("Sprout")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)

                        Text(dynamicGreeting)
                            .font(.subheadline)
                            .foregroundStyle(tappedEmojiFeedback != nil || focusedField == .password ? Color(hex: "#059669") : .secondary)
                            .multilineTextAlignment(.center)
                            .contentTransition(.numericText())
                            .animation(.spring(response: 0.35, dampingFraction: 0.8), value: dynamicGreeting)
                    }
                    .opacity(showHeader ? 1 : 0)
                    .offset(y: showHeader ? 0 : 16)

                    interactiveFeatureStrip
                        .opacity(showHeader ? 1 : 0)
                        .offset(y: showHeader ? 0 : 18)

                    authCard
                        .opacity(showCard ? 1 : 0)
                        .offset(y: showCard ? 0 : 28)
                        .offset(x: (shakeTrigger ? -8 : 0) + cardSwipeOffset * 0.25)

                    Button {
                        store.skipAuth()
                    } label: {
                        HStack(spacing: 6) {
                            Text("Skip for now — Use Locally")
                            Image(systemName: "arrow.right")
                                .font(.caption.weight(.bold))
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                    .opacity(showCard ? 1 : 0)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .sensoryFeedback(.selection, trigger: authMode)
        .sensoryFeedback(.impact(weight: .light), trigger: activeHighlightIndex)
        .sensoryFeedback(.impact(weight: .medium), trigger: selectedDemoChip)
        .sensoryFeedback(.error, trigger: shakeTrigger)
        .onChange(of: store.authErrorMessage) { _, newError in
            if newError != nil {
                triggerShake()
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.72)) {
                animateLogo = true
            }
            withAnimation(.easeOut(duration: 0.5).delay(0.12)) {
                showHeader = true
            }
            withAnimation(.spring(response: 0.65, dampingFraction: 0.84).delay(0.24)) {
                showCard = true
            }
            withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                floatPhase = true
            }
        }
    }

    // MARK: - Ambient Background

    private var backgroundMesh: some View {
        ZStack {
            Color(uiColor: .systemGroupedBackground)
                .ignoresSafeArea()

            Circle()
                .fill(Color(hex: "#10B981").opacity(0.18))
                .frame(width: 320, height: 320)
                .blur(radius: 60)
                .offset(
                    x: (floatPhase ? -90 : -60) + dragOffset.width * 0.2,
                    y: -280 + dragOffset.height * 0.2
                )

            Circle()
                .fill(Color(hex: "#3B82F6").opacity(0.10))
                .frame(width: 260, height: 260)
                .blur(radius: 60)
                .offset(
                    x: (floatPhase ? 120 : 90) - dragOffset.width * 0.15,
                    y: -180 - dragOffset.height * 0.15
                )
        }
    }

    // MARK: - Interactive Draggable & Reactive Hero Emblem

    private var heroEmblem: some View {
        ZStack {
            Circle()
                .fill(Color(hex: "#10B981").opacity(0.14))
                .frame(width: 136, height: 136)
                .scaleEffect(floatPhase ? 1.08 : 0.95)

            Circle()
                .stroke(Color(hex: "#10B981").opacity(0.24), lineWidth: 1.5)
                .frame(width: 158, height: 158)
                .scaleEffect(logoPulse ? 1.16 : 1.0)
                .opacity(logoPulse ? 0 : 0.75)

            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: "#10B981"), Color(hex: "#047857")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 88, height: 88)
                    .shadow(color: Color(hex: "#10B981").opacity(0.35), radius: 18, y: 8)

                Image(systemName: "leaf.fill")
                    .font(.system(size: 38, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 88, height: 88)
                    .rotationEffect(.degrees(logoPulse ? 14 : (animateLogo ? 0 : -18)))

                if focusedField == .password {
                    Text(showPassword ? "👀" : "🙈")
                        .font(.body)
                        .frame(width: 30, height: 30)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                        .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
                        .offset(x: 4, y: 4)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .offset(x: dragOffset.width * 0.35, y: dragOffset.height * 0.35)
            .rotation3DEffect(
                .degrees(Double(dragOffset.width) * 0.25),
                axis: (x: 0, y: 1, z: 0)
            )
            .rotation3DEffect(
                .degrees(Double(-dragOffset.height) * 0.25),
                axis: (x: 1, y: 0, z: 0)
            )
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragOffset = CGSize(
                            width: max(-45, min(45, value.translation.width)),
                            height: max(-45, min(45, value.translation.height))
                        )
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) {
                            dragOffset = .zero
                        }
                    }
            )
            .onTapGesture {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) {
                    logoPulse.toggle()
                    activeHighlightIndex = (activeHighlightIndex + 1) % highlights.count
                    selectedDemoChip = activeHighlightIndex
                    tappedEmojiFeedback = "✨ \(highlights[activeHighlightIndex].title)"
                }
            }

            floatingBadge("🌾", label: "Chakki Atta • 5 kg", x: -64, y: -36, parallax: 0.45, offset: floatPhase ? -5 : 5)
            floatingBadge("🍅", label: "Desi Tamatar • 1 kg", x: 66, y: -28, parallax: -0.35, offset: floatPhase ? 5 : -5)
            floatingBadge("🥛", label: "Amul Milk • 1 L", x: -58, y: 40, parallax: -0.4, offset: floatPhase ? 4 : -4)
            floatingBadge("🫖", label: "Chai Patti • In Stock", x: 62, y: 38, parallax: 0.5, offset: floatPhase ? -4 : 4)
        }
        .scaleEffect(animateLogo ? 1 : 0.6)
        .opacity(animateLogo ? 1 : 0)
    }

    private func floatingBadge(_ emoji: String, label: String, x: CGFloat, y: CGFloat, parallax: CGFloat, offset: CGFloat) -> some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                tappedEmojiFeedback = "\(emoji) \(label)"
            }
        } label: {
            Text(emoji)
                .font(.title3)
                .frame(width: 36, height: 36)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
        }
        .buttonStyle(.plain)
        .offset(
            x: x + dragOffset.width * parallax,
            y: y + offset + dragOffset.height * parallax
        )
    }

    // MARK: - Interactive Feature Showcase

    private var interactiveFeatureStrip: some View {
        VStack(spacing: 8) {
            TabView(selection: $activeHighlightIndex) {
                ForEach(Array(highlights.enumerated()), id: \.element.id) { index, item in
                    let isExpanded = selectedDemoChip == index
                    Button {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.8)) {
                            selectedDemoChip = isExpanded ? nil : index
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 12) {
                                Image(systemName: item.icon)
                                    .font(.headline.weight(.semibold))
                                    .foregroundStyle(Color(hex: item.colorHex))
                                    .frame(width: 40, height: 40)
                                    .background(Color(hex: item.colorHex).opacity(0.15), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.primary)
                                    Text(item.subtitle)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }

                                Spacer()

                                Image(systemName: isExpanded ? "chevron.up.circle.fill" : "play.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(Color(hex: item.colorHex))
                            }

                            if isExpanded {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.samplePrompt)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.secondary)

                                    HStack(spacing: 6) {
                                        ForEach(item.sampleResult, id: \.self) { chip in
                                            Text(chip)
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundStyle(Color(hex: item.colorHex))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .background(Color(hex: item.colorHex).opacity(0.13), in: Capsule())
                                        }
                                    }
                                }
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
                    }
                    .buttonStyle(.plain)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: selectedDemoChip == activeHighlightIndex ? 124 : 68)
            .animation(.spring(response: 0.38, dampingFraction: 0.82), value: selectedDemoChip)
            .animation(.spring(response: 0.38, dampingFraction: 0.82), value: activeHighlightIndex)

            HStack(spacing: 6) {
                ForEach(0..<highlights.count, id: \.self) { index in
                    Capsule()
                        .fill(activeHighlightIndex == index ? Color(hex: "#10B981") : Color.secondary.opacity(0.25))
                        .frame(width: activeHighlightIndex == index ? 18 : 6, height: 6)
                        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: activeHighlightIndex)
                        .onTapGesture {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                activeHighlightIndex = index
                            }
                        }
                }
            }
        }
    }

    // MARK: - Interactive Sign In / Create Account Card

    private var authCard: some View {
        VStack(spacing: 14) {
            // Sliding Pill Mode Switcher
            HStack(spacing: 4) {
                ForEach(AuthMode.allCases) { mode in
                    let isSelected = authMode == mode
                    Button {
                        switchAuthMode(to: mode)
                    } label: {
                        Text(mode.rawValue)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isSelected ? .white : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(Color(hex: "#10B981"))
                                        .matchedGeometryEffect(id: "authModePill", in: modeNamespace)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Color(uiColor: .tertiarySystemFill), in: Capsule())

            // Live Form Readiness Progress Bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.secondary.opacity(0.14))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#10B981"), Color(hex: "#059669")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geo.size.width * formCompletionProgress)
                        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: formCompletionProgress)
                }
            }
            .frame(height: 4)

            // Interactive Floating-Label Fields
            VStack(spacing: 12) {
                if authMode == .signUp {
                    floatingLabelField(
                        title: "Full Name",
                        text: $name,
                        icon: "person.fill",
                        isFocused: focusedField == .name,
                        isValid: !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ) {
                        TextField("", text: $name)
                            .textContentType(.name)
                            .focused($focusedField, equals: .name)
                            .submitLabel(.next)
                            .onSubmit { focusedField = .email }
                    }
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
                }

                floatingLabelField(
                    title: "Email Address",
                    text: $email,
                    icon: "envelope.fill",
                    isFocused: focusedField == .email,
                    isValid: isEmailValid
                ) {
                    TextField("", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .password }
                }

                // One-Tap Email Domain Quick-Fill Chips
                if showDomainSuggestions {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(emailDomains, id: \.self) { domain in
                                Button {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        email = email.trimmingCharacters(in: .whitespacesAndNewlines) + domain
                                        focusedField = .password
                                    }
                                } label: {
                                    Text(domain)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(Color(hex: "#059669"))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color(hex: "#10B981").opacity(0.14), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                floatingLabelField(
                    title: "Password (6+ chars)",
                    text: $password,
                    icon: "lock.fill",
                    isFocused: focusedField == .password,
                    isValid: false,
                    showClearButton: false
                ) {
                    HStack {
                        Group {
                            if showPassword {
                                TextField("", text: $password)
                            } else {
                                SecureField("", text: $password)
                            }
                        }
                        .textContentType(authMode == .signUp ? .newPassword : .password)
                        .focused($focusedField, equals: .password)
                        .submitLabel(.go)
                        .onSubmit {
                            if canSubmit { submitAuth() }
                        }

                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                showPassword.toggle()
                            }
                        } label: {
                            Image(systemName: showPassword ? "eye.slash.fill" : "eye.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Live Password Strength Meter + Kitchen Setup Chips in Create Account Mode
            if authMode == .signUp {
                if !password.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            ForEach(1...3, id: \.self) { level in
                                Capsule()
                                    .fill(passwordScore >= level ? passwordStrengthLabel.color : Color.secondary.opacity(0.2))
                                    .frame(height: 5)
                                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: passwordScore)
                            }
                            Text(passwordStrengthLabel.text)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(passwordStrengthLabel.color)
                        }

                        HStack(spacing: 12) {
                            requirementPill("6+ chars", met: password.count >= 6)
                            requirementPill("Number", met: password.rangeOfCharacter(from: .decimalDigits) != nil)
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                // Interactive Household & Diet Quick-Select Chips
                VStack(alignment: .leading, spacing: 8) {
                    Text("Quick Kitchen Setup")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 6) {
                        ForEach(householdOptions, id: \.self) { count in
                            let selected = store.householdSize == count
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    store.householdSize = count
                                }
                            } label: {
                                Text("\(count == 6 ? "6+" : "\(count)") 👤")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(selected ? .white : .primary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(
                                        selected ? Color(hex: "#10B981") : Color(uiColor: .tertiarySystemFill),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(DietaryPreference.allCases) { pref in
                                let selected = store.dietaryPreference == pref
                                Button {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                        store.dietaryPreference = pref
                                    }
                                } label: {
                                    Text(pref.rawValue)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(selected ? .white : .primary)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(
                                            selected ? Color(hex: "#059669") : Color(uiColor: .tertiarySystemFill),
                                            in: Capsule()
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            if let error = store.authErrorMessage {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption)
                    Text(error)
                        .font(.caption)
                }
                .foregroundStyle(.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(.opacity)
            }

            if let resetSentMessage {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                    Text(resetSentMessage)
                        .font(.caption)
                }
                .foregroundStyle(Color(hex: "#059669"))
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(.opacity)
            }

            Button(action: submitAuth) {
                HStack(spacing: 8) {
                    if store.isAuthLoading {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: authMode == .signUp ? "sparkles" : "arrow.right.circle.fill")
                            .font(.subheadline.weight(.bold))
                        Text(authMode == .signUp ? "Create Account & Sync" : "Sign In")
                            .font(.subheadline.weight(.bold))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .foregroundStyle(.white)
                .background(
                    canSubmit
                        ? AnyShapeStyle(LinearGradient(colors: [Color(hex: "#10B981"), Color(hex: "#059669")], startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(Color.gray.opacity(0.35)),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                )
                .shadow(color: canSubmit ? Color(hex: "#10B981").opacity(0.28) : .clear, radius: 10, y: 4)
                .scaleEffect(store.isAuthLoading ? 0.98 : 1.0)
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: canSubmit)
            }
            .buttonStyle(TactileButtonStyle())
            .disabled(!canSubmit || store.isAuthLoading)

            if authMode == .signIn && isEmailValid {
                Button("Forgot Password?") {
                    Task {
                        let sent = await store.sendPasswordReset(email: email.trimmingCharacters(in: .whitespacesAndNewlines))
                        if sent {
                            withAnimation {
                                resetSentMessage = "Password reset link sent to \(email)."
                            }
                        }
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(hex: "#059669"))
            }
        }
        .padding(20)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 16, y: 6)
        .gesture(
            DragGesture(minimumDistance: 24)
                .onChanged { value in
                    if abs(value.translation.width) > abs(value.translation.height) {
                        cardSwipeOffset = value.translation.width
                    }
                }
                .onEnded { value in
                    if value.translation.width < -50 && authMode == .signIn {
                        switchAuthMode(to: .signUp)
                    } else if value.translation.width > 50 && authMode == .signUp {
                        switchAuthMode(to: .signIn)
                    }
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                        cardSwipeOffset = 0
                    }
                }
        )
    }

    private func switchAuthMode(to mode: AuthMode) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
            authMode = mode
            store.authErrorMessage = nil
            resetSentMessage = nil
        }
    }

    private func floatingLabelField<Content: View>(
        title: String,
        text: Binding<String>,
        icon: String,
        isFocused: Bool,
        isValid: Bool,
        showClearButton: Bool = true,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isRaised = isFocused || !text.wrappedValue.isEmpty
        return HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isFocused ? Color(hex: "#10B981") : .secondary)
                .frame(width: 20)

            ZStack(alignment: .leading) {
                Text(title)
                    .font(isRaised ? .caption2.weight(.semibold) : .subheadline)
                    .foregroundStyle(isFocused ? Color(hex: "#10B981") : .secondary)
                    .offset(y: isRaised ? -11 : 0)
                    .animation(.spring(response: 0.25, dampingFraction: 0.8), value: isRaised)

                content()
                    .font(.subheadline)
                    .padding(.top, isRaised ? 10 : 0)
            }

            if showClearButton && isFocused && !text.wrappedValue.isEmpty {
                Button {
                    text.wrappedValue = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
            }

            if isValid {
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(Color(hex: "#10B981"))
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isFocused ? Color(hex: "#10B981") : Color.clear, lineWidth: 1.5)
        )
        .animation(.easeInOut(duration: 0.18), value: isFocused)
    }

    private func requirementPill(_ text: String, met: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: met ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 10, weight: .bold))
            Text(text)
                .font(.caption2.weight(.medium))
        }
        .foregroundStyle(met ? Color(hex: "#059669") : .secondary)
    }

    private func triggerShake() {
        withAnimation(.spring(response: 0.12, dampingFraction: 0.25)) {
            shakeTrigger = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) {
                shakeTrigger = false
            }
        }
    }

    private func submitAuth() {
        focusedField = nil
        resetSentMessage = nil
        Task {
            let success: Bool
            if authMode == .signUp {
                success = await store.signUpWithEmail(name: name, email: email, password: password)
            } else {
                success = await store.signInWithEmail(email: email, password: password)
            }
            if success {
                password = ""
            }
        }
    }
}

private struct TactileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

#Preview {
    let container = try! ModelContainer(for: PantryList.self, GroceryItem.self, StoredChatMessage.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    let store = SproutStore()
    store.configure(with: container.mainContext)
    return AuthView(store: store)
}
