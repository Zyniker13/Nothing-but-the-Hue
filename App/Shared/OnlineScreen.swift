import HueGame
import SwiftUI

struct OnlineScreen: View {
  @Environment(AppModel.self) private var model
  @State private var friends: [Friend] = []
  @State private var isStarting = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        Text("Game Center").font(.title.bold())
        if model.isSignedIn {
          newMatch
          matches
        } else {
          Text("Play someone far away. You each take your turn when you have a moment.")
          if GameCenter.shared.canShowSignIn {
            Button("Sign in to Game Center") { GameCenter.shared.showSignIn() }
              .buttonStyle(MainButton())
          } else {
            Text("Sign in to Game Center in your device’s Settings to begin.")
          }
        }
      }
      .frame(maxWidth: 560, alignment: .leading)
      .frame(maxWidth: .infinity)
      .padding(20)
    }
    .foregroundStyle(Color.ink)
    .background(Color.tabletop.ignoresSafeArea())
    .task { await model.refreshOnline() }
    .refreshable { await model.refreshOnline() }
  }

  private var newMatch: some View {
    CardPanel {
      Text("Start a duel").font(.headline)
      Button("Find me a rival") { begin(nil) }.buttonStyle(MainButton())
      if friends.isEmpty {
        Button("Invite a friend") {
          Task { friends = await model.online?.service.friends() ?? [] }
        }
        .buttonStyle(OutlineButton())
      } else {
        ForEach(friends) { friend in
          Button(friend.name) { begin(friend.id) }.buttonStyle(PlainRowButton())
        }
      }
    }
    .disabled(isStarting)
  }

  @ViewBuilder private var matches: some View {
    if model.onlineMatches.isEmpty {
      Text("You have no duels yet.").foregroundStyle(Color.faintInk)
    }
    ForEach(model.onlineMatches) { match in
      let status = model.onlineStatus[match.id] ?? .waiting
      CardPanel {
        Text(model.rivalName(in: match)).font(.headline)
        Text(words(status)).foregroundStyle(Color.faintInk)
        switch status {
        case .resigned:
          EmptyView()
        case .finished:
          Button("Look back") { Task { await model.open(match) } }.buttonStyle(PlainRowButton())
        case .yourMove, .waiting:
          Button("Open") { Task { await model.open(match) } }.buttonStyle(PlainRowButton())
          Button("Give up this duel", role: .destructive) { Task { await model.resign(match) } }
            .font(.callout)
        }
      }
    }
  }

  private func words(_ status: OnlinePlay.Status) -> String {
    switch status {
    case .yourMove: "Your move"
    case .waiting: "Waiting for your rival"
    case .finished: "Finished"
    case .resigned(let bySelf): bySelf ? "You gave up" : "Your rival gave up"
    }
  }

  private func begin(_ friend: String?) {
    isStarting = true
    Task {
      await model.newOnlineMatch(invite: friend)
      isStarting = false
    }
  }
}
