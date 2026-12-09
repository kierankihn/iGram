import Cocoa
import TelegramCore

import SwiftSignalKit
import Postbox
import HostedRows
import TGUIKit
import AvatarEditorUI
import TelegramContext
import TelegramUtils
import WebAppUI
import InAppSettings

func ayuFormattedPeerId(_ peerId: PeerId, mode: AyuPeerIdDisplay) -> String? {
    let rawId = peerId.id._internalGetInt64Value()
    switch mode {
    case .hidden:
        return nil
    case .telegramApi:
        return "\(rawId)"
    case .botApi:
        switch peerId.namespace {
        case Namespaces.Peer.CloudGroup:
            return "-\(rawId)"
        case Namespaces.Peer.CloudChannel:
            return "-100\(rawId)"
        default:
            return "\(rawId)"
        }
    }
}

private let ayuDateFormatterLock = NSLock()

private let ayuRegistrationDateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.setLocalizedDateFormatFromTemplate("MMMMyyyy")
    return formatter
}()

private let ayuCalendarDateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateStyle = .long
    formatter.timeStyle = .none
    return formatter
}()

private let ayuRegistrationAnchors: [(Int64, Int64)] = [
    (1_000_000, 1_375_315_200),
    (10_000_000, 1_388_534_400),
    (100_000_000, 1_420_070_400),
    (200_000_000, 1_456_790_400),
    (300_000_000, 1_477_958_400),
    (400_000_000, 1_501_545_600),
    (500_000_000, 1_514_764_800),
    (600_000_000, 1_525_132_800),
    (700_000_000, 1_538_352_000),
    (800_000_000, 1_546_300_800),
    (900_000_000, 1_556_668_800),
    (1_000_000_000, 1_567_296_000),
    (1_100_000_000, 1_577_836_800),
    (1_200_000_000, 1_583_020_800),
    (1_300_000_000, 1_588_291_200),
    (1_400_000_000, 1_596_240_000),
    (1_500_000_000, 1_606_780_800),
    (1_600_000_000, 1_612_137_600),
    (1_700_000_000, 1_614_556_800),
    (1_800_000_000, 1_619_827_200),
    (1_900_000_000, 1_625_097_600),
    (2_000_000_000, 1_630_454_400),
    (2_147_483_647, 1_638_316_800),
    (5_000_000_000, 1_640_995_200),
    (5_500_000_000, 1_654_041_600),
    (6_000_000_000, 1_675_209_600),
    (6_500_000_000, 1_690_848_000),
    (7_000_000_000, 1_709_251_200),
    (7_500_000_000, 1_725_148_800),
    (8_000_000_000, 1_740_787_200),
]

func ayuFormattedDC(_ dc: Int) -> String? {
    switch dc {
    case 1, 3:
        return "DC\(dc), Miami FL, USA"
    case 2, 4:
        return "DC\(dc), Amsterdam, NL"
    case 5:
        return "DC\(dc), Singapore, SG"
    default:
        return nil
    }
}

private func ayuDatacenterId(from representations: [TelegramMediaImageRepresentation]) -> Int? {
    for representation in representations {
        if let resource = representation.resource as? CloudPeerPhotoSizeMediaResource, resource.datacenterId > 0 {
            return resource.datacenterId
        }
        if let resource = representation.resource as? TelegramMultipartFetchableResource, resource.datacenterId > 0 {
            return resource.datacenterId
        }
    }
    return nil
}

func ayuFormattedPeerDC(_ peer: Peer, cachedData: CachedPeerData?) -> String? {
    if let channelData = cachedData as? CachedChannelData, channelData.statsDatacenterId > 0,
       let formatted = ayuFormattedDC(Int(channelData.statsDatacenterId)) {
        return formatted
    }
    if let dc = ayuDatacenterId(from: peer.profileImageRepresentations), let formatted = ayuFormattedDC(dc) {
        return formatted
    }
    let cachedRepresentations: [TelegramMediaImageRepresentation]
    if let userData = cachedData as? CachedUserData, let photo = userData.photo {
        cachedRepresentations = photo.representations
    } else if let channelData = cachedData as? CachedChannelData, let photo = channelData.photo {
        cachedRepresentations = photo.representations
    } else if let groupData = cachedData as? CachedGroupData, let photo = groupData.photo {
        cachedRepresentations = photo.representations
    } else {
        cachedRepresentations = []
    }
    if let dc = ayuDatacenterId(from: cachedRepresentations), let formatted = ayuFormattedDC(dc) {
        return formatted
    }
    return nil
}

func ayuEstimatedRegistrationTimestamp(_ rawUserId: Int64) -> TimeInterval? {
    guard rawUserId > 0, let first = ayuRegistrationAnchors.first, let last = ayuRegistrationAnchors.last else {
        return nil
    }
    if rawUserId <= first.0 {
        return TimeInterval(first.1)
    }
    if rawUserId >= last.0 {
        return TimeInterval(last.1)
    }
    for index in 0 ..< (ayuRegistrationAnchors.count - 1) {
        let lower = ayuRegistrationAnchors[index]
        let upper = ayuRegistrationAnchors[index + 1]
        if rawUserId >= lower.0 && rawUserId <= upper.0 {
            let fraction = Double(rawUserId - lower.0) / Double(upper.0 - lower.0)
            return TimeInterval(lower.1) + fraction * TimeInterval(upper.1 - lower.1)
        }
    }
    return TimeInterval(last.1)
}

func ayuFormattedRegistrationDate(_ peerId: PeerId) -> String? {
    guard peerId.namespace == Namespaces.Peer.CloudUser,
          let timestamp = ayuEstimatedRegistrationTimestamp(peerId.id._internalGetInt64Value()) else {
        return nil
    }
    let date = Date(timeIntervalSince1970: timestamp)
    ayuDateFormatterLock.lock()
    let formatted = ayuRegistrationDateFormatter.string(from: date)
    ayuDateFormatterLock.unlock()
    return "~ \(formatted)"
}

func ayuPeerDateInfo(_ peer: Peer, cachedData: CachedPeerData?) -> (isJoined: Bool, text: String)? {
    let timestamp: Int32
    let isJoined: Bool
    if let channelData = cachedData as? CachedChannelData, let invitedOn = channelData.invitedOn, invitedOn > 0 {
        timestamp = invitedOn
        isJoined = true
    } else if let channel = peer as? TelegramChannel, channel.creationDate > 0 {
        timestamp = channel.creationDate
        isJoined = false
    } else if let group = peer as? TelegramGroup, group.creationDate > 0 {
        timestamp = group.creationDate
        isJoined = false
    } else {
        return nil
    }
    let date = Date(timeIntervalSince1970: TimeInterval(timestamp))
    ayuDateFormatterLock.lock()
    let formatted = ayuCalendarDateFormatter.string(from: date)
    ayuDateFormatterLock.unlock()
    return (isJoined, formatted)
}



class PeerInfoState : Equatable {
    
    static func ==(lhs:PeerInfoState, rhs:PeerInfoState) -> Bool {
        return false
    }
}

protocol PeerInfoEntryStableId {
    func isEqual(to: PeerInfoEntryStableId) -> Bool
    var hashValue: Int { get }
}

struct IntPeerInfoEntryStableId: PeerInfoEntryStableId {
    let value: Int
    
    func isEqual(to: PeerInfoEntryStableId) -> Bool {
        if let to = to as? IntPeerInfoEntryStableId, to.value == self.value {
            return true
        } else {
            return false
        }
    }
    
    var hashValue: Int {
        return self.value.hashValue
    }
}



protocol PeerInfoEntry {
    var stableId: PeerInfoEntryStableId { get }
    func isEqual(to: PeerInfoEntry) -> Bool
    func isOrderedBefore(_ entry: PeerInfoEntry) -> Bool
    func item<C: AccountContextProtocol>(initialSize:NSSize, arguments:PeerInfoArguments<C>) -> HostedRowItem
}


func peerInfoEntries<Context: AccountContextProtocol>(view: PeerView, threadData: MessageHistoryThreadData?, threadPeer: EnginePeer?, arguments: PeerInfoArguments<Context>, inputActivities: [PeerId: PeerInputActivity], channelMembers: [RenderedChannelParticipant], mediaTabsData: PeerMediaTabsData, inviteLinksCount: Int32, joinRequestsCount: Int32, availableReactions: AvailableReactions?, source: PeerInfoController<Context>.Source, stories: PeerExpiringStoryListContext.State?, personalChannel: UserInfoPersonalChannel?, revenueState: StarsRevenueStatsContextState?, tonRevenueState: StarsRevenueStatsContextState?, webAppPermissionsState: WebAppPermissionsState?, savedMuicProfileState: ProfileSavedMusicContext.State?, globalNotificationSettings: GlobalNotificationSettings) -> [PeerInfoEntry] {
    let mutedByDefault = peerViewMainPeer(view).map { !globalNotificationSettings.postboxAccessor.defaultIncludePeer($0) } ?? false
    if let threadData = threadData {
        return topicInfoEntries(view: view, threadData: threadData, threadPeer: threadPeer, arguments: arguments, mediaTabsData: mediaTabsData)
    } else if arguments is TopicInfoArguments<Context> {
        return []
    } else if peerViewMainPeer(view) is TelegramUser {
        let entries = userInfoEntries(view: view, arguments: arguments, mediaTabsData: mediaTabsData, source: source, stories: stories, personalChannel: personalChannel, revenueState: revenueState, tonRevenueState: tonRevenueState, webAppPermissionsState: webAppPermissionsState, savedMuicProfileState: savedMuicProfileState, mutedByDefault: mutedByDefault)
        return PeerInfoLoomEditEntry.replace(entries, arguments: arguments, view: view)
    } else if let channel = peerViewMainPeer(view) as? TelegramChannel {
        switch channel.info {
        case .broadcast:
            let entries = channelInfoEntries(view: view, arguments: arguments, mediaTabsData: mediaTabsData, inviteLinksCount: inviteLinksCount, joinRequestsCount: joinRequestsCount, availableReactions: availableReactions, stories: stories, revenueState: revenueState, tonRevenueState: tonRevenueState, mutedByDefault: mutedByDefault)
            return PeerInfoLoomEditEntry.replace(entries, arguments: arguments, view: view)
        case .group:
            let entries = groupInfoEntries(view: view, arguments: arguments, inputActivities: inputActivities, channelMembers: channelMembers, mediaTabsData: mediaTabsData, inviteLinksCount: inviteLinksCount, joinRequestsCount: joinRequestsCount, availableReactions: availableReactions, revenueState: revenueState, mutedByDefault: mutedByDefault)
            return PeerInfoLoomEditEntry.replace(entries, arguments: arguments, view: view)
        }
    } else if peerViewMainPeer(view) is TelegramGroup {
        let entries = groupInfoEntries(view: view, arguments: arguments, inputActivities: inputActivities, mediaTabsData: mediaTabsData, inviteLinksCount: inviteLinksCount, joinRequestsCount: joinRequestsCount, availableReactions: availableReactions, revenueState: revenueState, mutedByDefault: mutedByDefault)
        return PeerInfoLoomEditEntry.replace(entries, arguments: arguments, view: view)
    }
    return []
}
