import SwiftUI
import SoultiedCore

/*
 * You each made a place (you both got the app, say, before either of you sent an invite), and now one of you has the
 * other's invite: this moves you into theirs. It opens by itself when an invite link opens the app while you're on
 * your own, or from "They sent me one" on Home. (Before you have a place at all, SetupView's Join does this.)
 */

@MainActor @Observable
final class JoinInstead {
    static let shared = JoinInstead()
    /// counts up each time it's asked for
    private(set) var asked = 0
    func ask() { asked += 1 }
}

struct JoinInsteadCard: View {
    let app: AppModel
    let place: PlaceModel
    @State var code: String
    @State private var invite: Invite?
    @State private var problem: String?
    @State private var busy = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(invite.map { "\($0.hostName) saved you a seat" } ?? "Take your seat").font(.pxTitle).foregroundStyle(Color.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            if let i = invite {
                HStack(spacing: 12) {
                    HeadView(look: i.hostAvatar, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(i.spaceName).font(.pxBodyBold).foregroundStyle(Color.inkSoft)
                        Text("You move in as you are: same name, same character.").font(.pxSmall).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .pxInset()
                Text("The place you started on your own closes behind you.").font(.pxSmall).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Paste the link or the code your person sent. You’ll move into their place, just as you are.")
                    .font(.pxBody).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
                PixelField(placeholder: "ST-…", text: $code, limit: 300)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
            }
            if let p = problem {
                Text(p).font(.pxSmall).foregroundStyle(Color(hex: "#7f3835")).padding(10).frame(maxWidth: .infinity, alignment: .leading).pxInset()
            }
            Button(busy ? "One moment…" : invite == nil ? "Find the invite" : "Move in →") {
                Haptics.tap()
                Task { if invite == nil { await find() } else { await join() } }
            }
            .buttonStyle(.px(.terracotta, wide: true))
            .disabled(busy || code.trimmingCharacters(in: .whitespaces).count < 6)
        }
        .padding(20)
        .task { if !code.isEmpty { await find() } }
    }

    @MainActor
    private func find() async {
        busy = true
        defer { busy = false }
        problem = nil
        if Places.cleanCode(code) == place.space?.inviteCode {
            problem = "That’s your own invite. It’s for your person: send it to them."
            return
        }
        guard let i = await app.lookupInvite(code) else {
            problem = "We couldn’t find that invite. Check the code, or ask your person to send it again."
            return
        }
        if i.expiresAtMs < Values.nowMs() {
            problem = "That invite has run out. Ask \(i.hostName) for a fresh one."
            return
        }
        invite = i
    }

    @MainActor
    private func join() async {
        busy = true
        defer { busy = false }
        problem = nil
        switch await app.joinInstead(code: code) {
        case .ok:
            Haptics.success()
            FloatingCard.shared.close()
        case .notFound: problem = "We couldn’t find that invite. Check the code, or ask your person to send it again."
        case .expired: problem = "That invite has run out. Ask your person for a fresh one."
        case .full: problem = "Someone’s already sitting in that seat."
        case .failed(let s): problem = s
        }
    }
}
