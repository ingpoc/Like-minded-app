"use strict";

const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const test = require("node:test");

const root = path.resolve(__dirname, "..");

function read(rel) {
  return fs.readFileSync(path.join(root, rel), "utf8");
}

test("iOS Meet keeps UPCOMING MEETUP on one line beside the countdown", () => {
  const meet = read("apps/ios-macos/Sources/LikemindedApp/Views/MeetView.swift");
  assert.match(meet, /Text\("Upcoming meetup"\)/);
  assert.match(meet, /fixedSize\(horizontal: true, vertical: false\)/);
  assert.match(meet, /layoutPriority\(1\)/);
});

test("Meet, Soulmate, and Recap reserve a tab-bar scroll inset", () => {
  const container = read("apps/ios-macos/Sources/LikemindedApp/Views/Shared/PrototypeComponents.swift");
  assert.match(container, /padding\(\.bottom, 120\)/);
  assert.match(container, /contentMargins\(\.bottom, 120, for: \.scrollContent\)/);
});

test("macOS onboarding location field keeps a visible pin icon", () => {
  const mac = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  assert.match(mac, /trailingIcon: "mappin"/);
  assert.match(mac, /frame\(width: 20, height: 20\)/);
});

test("macOS recap monograms use uppercase full-name initials", () => {
  const mac = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  const avatar = read("apps/ios-macos/Sources/LikemindedMac/MacDesignSystem.swift");
  assert.match(mac, /LMMonogramAvatar\(name: match\.name, size: 40\)/);
  assert.match(avatar, /LMMonogramAvatar\(name: initials\.uppercased\(\), size: size\)/);
});

test("iOS video call keeps the You preview above Participants", () => {
  const meet = read("apps/ios-macos/Sources/LikemindedApp/Views/MeetView.swift");
  assert.match(meet, /accessibilityLabel\("You"\)/);
  assert.match(meet, /frame\(width: 96, height: 128\)/);
  assert.match(meet, /CallControl\(icon: "person.2.fill", title: "Participants"\)/);
  const youIndex = meet.indexOf('accessibilityLabel("You")');
  const participantsIndex = meet.indexOf('title: "Participants"');
  assert.ok(youIndex > 0 && participantsIndex > youIndex, "You preview must sit above Participants");
});

test("macOS video call safety copy wraps instead of truncating", () => {
  const mac = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  assert.match(mac, /Be present, be kind, and listen with an open heart\./);
  assert.match(mac, /fixedSize\(horizontal: false, vertical: true\)/);
  assert.doesNotMatch(mac, /listen with an o\.\.\./);
});

test("iOS chat has a back button and a high-contrast placeholder", () => {
  const chat = read("apps/ios-macos/Sources/LikemindedApp/Views/SoulmateView.swift");
  assert.match(chat, /PrototypeBackButton\(label: "Back"\)/);
  assert.match(chat, /foregroundStyle\(LMColor\.inkTertiary\)/);
  assert.match(chat, /Message \\\(partnerName\)…/);
});

test("Notifications never label future Earlier rows as Now", () => {
  const ios = read("apps/ios-macos/Sources/LikemindedApp/Views/NotificationsView.swift");
  const mac = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  assert.match(ios, /if seconds < 0 \{ return LikemindedDate\.short\(iso\) \}/);
  assert.match(ios, /return "Upcoming"/);
  assert.match(mac, /return "Upcoming"/);
  assert.match(ios, /return "Earlier"/);
  assert.match(mac, /return "Earlier"/);
  assert.doesNotMatch(ios, /if date > Date\(\) \{ return "Today" \}/);
  assert.doesNotMatch(mac, /if date > Date\(\) \{ return "Today" \}/);
});

test("macOS settings keep a single Age range track", () => {
  const slider = read("apps/ios-macos/Sources/LikemindedMac/MacDesignSystem.swift");
  const body = slider.slice(slider.indexOf("struct MacAgeRangeSlider"), slider.indexOf("struct MacRadioCard"));
  assert.match(body, /accessibilityLabel\("Minimum age"\)/);
  assert.match(body, /accessibilityLabel\("Maximum age"\)/);
  assert.doesNotMatch(body, /Slider\(/);
});

test("macOS chat fixtures load the selected thread", () => {
  const fixtures = read("apps/ios-macos/Sources/LikemindedMac/MacPrototypeData.swift");
  const chat = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  assert.match(fixtures, /case "fixture-meera":/);
  assert.match(fixtures, /Yes! That sounds perfect\./);
  assert.match(chat, /message\.senderId != match\.userId/);
});

test("Welcome and macOS canvases have silent native overflow, not a scroll cue", () => {
  const root = read("apps/ios-macos/Sources/LikemindedMac/MacRootView.swift");
  const mac = read("apps/ios-macos/Sources/LikemindedMac/MacDesignSystem.swift");
  const screens = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  const ios = read("apps/ios-macos/Sources/LikemindedApp/Views/AuthGateView.swift");
  const canvas = mac.slice(mac.indexOf("struct MacScrollCanvas"), mac.indexOf("struct MacPrimaryButtonStyle"));
  assert.doesNotMatch(mac + ios, /scroll-for-more|Scroll for more|MacScrollCue|MacVisibleScroller|showsCue|barHeight/);
  for (const scroller of [canvas, ios.slice(ios.indexOf("private struct AuthWelcomeScroller"))]) {
    assert.match(scroller, /ScrollView\(\.vertical\)/);
    assert.match(scroller, /scrollBounceBehavior\(\.basedOnSize\)/);
    assert.doesNotMatch(scroller, /showsIndicators:\s*true|scrollIndicators\(\.visible\)|autohidesScrollers|scrollerStyle/);
    assert.match(scroller, /proxy\.size\.height - 1/);
  }
  assert.match(screens, /MacScrollCanvas\(centerContentWhenFits: true\)/);
  assert.ok(screens.indexOf("AuthTermsFooter(", screens.indexOf("private var welcome")) > screens.indexOf(".background(LMColor.canvas)", screens.indexOf("private var welcome")));
  assert.ok(ios.indexOf("AuthTermsFooter(") > ios.indexOf(".frame(maxWidth: .infinity)", ios.indexOf("AuthWelcomeScroller {")));
  assert.match(root, /\.notifications/);
  // Padded content plus the validation marker must not create overflow by itself.
  const number = (source, regex) => Number(source.match(regex)?.[1]);
  const insets = number(root, /\.padding\(\.top, (\d+)\)/) +
    number(root, /\.padding\(\.bottom, (\d+)\)/) +
    number(canvas, /\.padding\(\.bottom, (\d+)\)/) +
    number(canvas, /\.frame\(height: (\d+)\)/);
  assert.equal(number(root, /proxy\.size\.height - (\d+)\)/), insets);
});

test("macOS uses a practical 1120 by 800 floor and compact fixed panels", (t) => {
  const mac = read("apps/ios-macos/Sources/LikemindedMac/MacDesignSystem.swift");
  const screens = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  const root = read("apps/ios-macos/Sources/LikemindedMac/MacRootView.swift");
  const tokens = read("apps/ios-macos/Sources/Shared/LikemindedDesignSystem.swift");
  const social = read("apps/ios-macos/Sources/Shared/SocialAuthButtonsView.swift");
  const orb = tokens.slice(tokens.indexOf("struct LMVoiceOrb:"), tokens.indexOf("struct LMVoiceNotePreview:"));
  const meet = read("apps/ios-macos/Sources/LikemindedMac/MacMeetOverviewConceptView.swift");
  const number = (source, regex) => {
    const match = source.match(regex);
    assert.ok(match, String(regex));
    return Number(match[1]);
  };
  const part = (start, end) => screens.slice(screens.indexOf(start), screens.indexOf(end, screens.indexOf(start) + start.length));
  const metric = (name) => number(mac, new RegExp("static let " + name + ": CGFloat = (\\d+)"));
  assert.equal(metric("minWidth"), 1120);
  assert.equal(metric("minHeight"), 800);
  assert.equal(metric("defaultWidth"), 1200);
  assert.equal(metric("defaultHeight"), 820);
  assert.match(mac, /window\.contentMinSize = minSize/);
  assert.match(mac, /window\.minSize = minSize/);

  // Source-derived budgets: .large text, 130% line-height envelope, bounded
  // fixture copy at the stated width. Native fitting-size/captures remain the
  // release gate. Long user strings and AX type retain overflow reachability.
  const line = (token) => Math.ceil(1.3 * number(tokens, new RegExp("static var " + token + ": Font \\{ LikemindedTypography.scaled\\(size: (\\d+)")));
  const [title, section, body, small, button, label, display, metricLine] =
    ["screenTitle","sectionTitle","body","secondary","button","eyebrow","display","metric"].map(line);
  const sum = (xs) => xs.reduce((a,b) => a+b,0);
  const stack = (gap, ...xs) => sum(xs) + Math.max(0,xs.length-1)*gap;
  const inset = number(root, /proxy\.size\.height - (\d+)\)/);
  const pinned = 2 * number(root, /\.meetVideoCall \? 0 : (\d+)\)/);
  const canvasWidth = metric("minWidth") - number(root, /\.frame\(width: (220)\)/) - 2 * number(root, /\.padding\(\.horizontal, (28)\)/);
  assert.equal(canvasWidth, 844);
  const pad = 2 * number(mac, /\.padding\(compact \? (\d+) : 22\)/);
  const gap = number(mac, /spacing: compact \? (\d+) : 16/);
  const panel = (...xs) => pad + stack(gap,...xs);
  const action = button + 20; // MacPrimaryButtonStyle vertical padding.
  const nativeControl = 28; // conservative ordinary macOS picker/button envelope.
  const chip = small + 16;
  const footer = 1 + 42 + 24; // LMStickyFooter, LMPrimaryButtonStyle.

  const welcome = part("private var welcome:", "private var meetOverview:");
  const authButton = number(social, /\.frame\(minHeight: (\d+)\)/);
  const welcomeOrb = number(welcome, /LMVoiceOrb\(size: (\d+)\)/) + number(orb, /height: size \+ (28)\)/);
  const welcomeTotal = stack(8,section,welcomeOrb,stack(8,2*display+4,2*body+5),48,stack(12,authButton,authButton,authButton)) + 20+8+20+1 + 2*small+16+20;

  const profile = part("private func profileSurface(", "private func profileCard(");
  const profileCard = part("private func profileCard(", "private func profileSignalPill(");
  const portrait = number(profileCard, /size: (\d+), displayName: name/);
  const profileWidth = number(profile, /\.frame\(width: (\d+)\)/);
  assert.ok(canvasWidth-profileWidth-12-pad >= 3*170+2*10, "three signal columns at minimum width");
  const identity = panel(stack(8,portrait+6,title,body,small+12,3*body+8,action,action));
  const interests = panel(section, stack(8,chip,chip)); // up to 5 visible interests + overflow chip.
  const signals = panel(stack(8,action,2*small,stack(10,2*small+2+12,2*small+2+12)));
  const placement = panel(stack(8,section,body,stack(6,30,30,30),small,2*small));
  const profileHeader = Math.max(title,2*small)+10;
  const profileTotal = inset+profileHeader+Math.max(stack(10,identity,interests),stack(10,signals,placement));
  const profileConcern = profileTotal + 8 + panel(action);

  const settings = part("private var settingsSoulmate:", "private func settingsNavButton");
  const settingsDetail = part("private var settingsDetailPanel:", "private var soulmateDiscoveryBinding");
  const settingsNav = panel(section,stack(4,...Array(10).fill(button+16),9));
  const radio = button + 4 + small + 14; // two lines and reduced vertical padding.
  assert.match(mac,/\.padding\(\.vertical, 7\)/);
  assert.match(settingsDetail,/Privacy policy section/);
  assert.doesNotMatch(settingsDetail,/ScrollView/);
  const settingsPane = (...xs) => inset+Math.max(settingsNav,panel(...xs));
  const settingsSoulmate = inset+Math.max(settingsNav,panel(stack(8,stack(6,title,2*body),3*small+16,stack(8,small,nativeControl),stack(8,small,button+10+18),stack(8,small,stack(6,radio,radio,radio)),action,small)));
  const faq = stack(13,...Array(3).fill(stack(5,label,section,body,2*body)));
  const help = settingsPane(section,faq,9,2*small,Math.max(2*body+16,action),small);
  const privacy = settingsPane(section,nativeControl,2*small,stack(8,section,nativeControl,body,stack(8,body,2*body,body,2*body,5*body),2*small,body));

  const circle = part("private var circleDetailScreen:", "private func circleDetailTabContent");
  const community = part("private var communityDetailScreen:", "private var communityDetailTabContent");
  const circleHero = number(circle, /height: (\d+),/);
  const communityHero = number(community, /height: (\d+),/);
  const circleDetail = inset+stack(10,circleHero,small,action,chip,panel(section,stack(14,2*body,chip,button+2*small+8+28)));
  const communityDetail = inset+stack(10,communityHero,2*small+8,chip,panel(section,stack(8,...Array(3).fill(2*body+14))));

  const featured = part("private func soulmateFeaturedMatchPlate(", "private func soulmateDeferredMatchPlate(");
  assert.match(screens,/MacPagedCollection\(items: Array\(appState.soulmateMatches.dropFirst\(\)\), pageSize: 4\)/);
  assert.match(screens,/MacPagedCollection\(items: appState.soulmateMatches, pageSize: 6\)/);
  const reveal = stack(14,2*body,56);
  assert.match(featured,/\.frame\(width: 180\)/);
  const soulmate = inset+2*number(featured,/\.padding\((\d+)\)/)+stack(6,Math.max(stack(6,2*title,3*body),reveal),stack(6,title,2*small,44,2*chip+6,body,2*body,2*body,42,48,label));
  const soulmateDetail = inset+Math.max(stack(8,...Array(6).fill(56),nativeControl), stack(10,72,44,3*body,panel(section,stack(8,chip,chip)),48));

  const event = part("private var createEvent:", "private var eventPreviewCoverAsset");
  const communityForm = part("private var createCommunity:", "private var draftCommunityThemes");
  const formField = stack(6,small,body+16);
  const eventFormHeight = stack(8,formField,formField,formField,stack(6,small,3*body+16),action,small);
  const preview = stack(8,section,stack(8,number(event,/height: (\d+),/),2*section,small,small,2*small,1,5*body,chip)+24);
  const createEvent = pinned+footer+stack(8,stack(10,Math.max(title,2*body),action),Math.max(eventFormHeight,preview));
  const createCommunity = pinned+footer+Math.max(panel(section,stack(8,formField,stack(6,small,2*body+16),formField,small)),panel(section,stack(10,number(communityForm,/height: (\d+),/),2*body,chip,chip)));

  const onboarding = part("private var profileOnboarding:", "private var profileBasicsStepPanel:");
  assert.doesNotMatch(onboarding,/MacWindowMetrics\.minHeight|MacWindowMetrics\.minWidth/);
  const stepHead = stack(10,3,title,0);
  const basics = pinned+stepHead+panel(44,formField+8,formField+8,small+7+nativeControl+24,stack(10,small,stack(8,34,34),action,small),small,action);
  const voice = part("private var profileVoiceStepPanel:", "private var profileJoinCircleStepPanel:");
  const history = number(voice,/frame\(minHeight: 120, maxHeight: (\d+)\)/);
  assert.match(voice,/AnyLayout\(HStackLayout/);
  const voiceCard = stack(8,120+46+12+28,metricLine,section,3*body,stack(6,42,42))+28;
  const typedCard = panel(section,2*small,button,history,stack(10,4*body+16,action,small)+16,2*small,nativeControl);
  const voiceStep = pinned+stepHead+Math.max(stack(10,voiceCard,panel(64)),typedCard);
  const circleStep = pinned+stepHead+panel(section,2*small,2*(small+7+body+24)+gap,3*body,42);
  const recap = pinned+stack(8,label,title,3*body+10,Math.max(stack(8,panel(section,metricLine+small+6,2*chip+8),panel(section,stack(8,4*body+16,action))),panel(section,stack(8,...Array(5).fill(60),nativeControl))))+8;
  const callTile = number(part("private func callTile(", "private var callControls:"),/\.frame\(height: (\d+)\)/);
  const call = 32+stack(6,section+body+4,small+16,2*small+16,nativeControl,Math.max(2*callTile+10,stack(8,panel(button,1,stack(8,...Array(7).fill(number(part("private var meetVideoCall:", "private var activeCallMeeting:"),/MacAvatar\(initials: String\(participant.prefix\(1\)\), size: (\d+)\)/)),24)),panel(button,2*small))),56);
  const meetHeight = inset+stack(20,label+6+title,stack(12,label,section,small,small,40)+48,stack(14,section,stack(10,...Array(3).fill(body+small+3+12)))+40);
  assert.match(meet,/appState.pastMeetings.prefix\(3\)/);
  const editProfile = inset+Math.max(stack(10,section,small,2*small+4+16,section,stack(8,...Array(5).fill(small+4+8)))+28,panel(section,chip,1,section,label,4*body+28,action));
  const budgets = {
    "Welcome expanded": welcomeTotal, "Meet":meetHeight, "Profile":profileTotal, "Profile concern":profileConcern, "Edit Profile":editProfile,
    "Signals":profileTotal-action-gap, "Settings Account":settingsPane(section,...Array(3).fill(formField+8),2*small),
    "Settings Privacy (longest page)":privacy, "Settings Notifications":settingsPane(section,...Array(3).fill(nativeControl),2*small),
    "Settings Soulmate":settingsSoulmate,"Settings Connected apps":settingsPane(section,body,body,body),
    "Settings Appearance":settingsPane(section,40,2*small),"Settings Language":settingsPane(section,nativeControl,2*small),
    "Settings Help":help,"Settings How it works":settingsPane(section,faq,2*small+8),
    "Circle detail tabs":circleDetail,"Community detail tabs":communityDetail,"Soulmate overview":soulmate,
    "Soulmate detail":soulmateDetail,"Create Event":createEvent,"Create Community":createCommunity,
    "Onboarding basics":basics,"Onboarding interview":voiceStep,"Onboarding circle":circleStep,"Recap":recap,"Call":call
  };
  for (const [screen,height] of Object.entries(budgets)) {
    t.diagnostic(`${screen}: ${height} pt`);
    assert.ok(height <= metric("minHeight"), `${screen} source budget ${height} exceeds the content floor`);
  }
  // Growing collections are explicitly not used to size the minimum window.
  assert.match(root,/MacScrollCanvas/);
  assert.match(screens,/ForEach\(Array\(browseGridCommunities.enumerated\(\)\)/);
  assert.match(screens,/ForEach\(Array\(filteredCommunityMembers.enumerated\(\)\)/);
});

test("P2 screens use Messages, What you care about, and 14 pt labels", () => {
  const chat = read("apps/ios-macos/Sources/LikemindedApp/Views/SoulmateView.swift");
  const profile = read("apps/ios-macos/Sources/LikemindedApp/Views/ProfilePrototypeView.swift");
  const mac = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  const circles = read("apps/ios-macos/Sources/LikemindedApp/Views/CommunitiesPrototypeView.swift");
  assert.match(chat, /ScreenContainer\(title: "Messages", subtitle: "Messages"\)/);
  assert.match(profile, /Text\("What you care about"\)/);
  assert.match(mac, /Text\("What you care about"\)/);
  assert.match(mac, /chat\(title: "Messages", compact: false\)/);
  assert.match(circles, /subtitle: "Circles"/);
  assert.match(circles, /LMMonogramAvatar\(name: member\.name, size: 40\)/);
});

test("disabled macOS onboarding actions stay on inkSecondary contrast", () => {
  const mac = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  const buttons = read("apps/ios-macos/Sources/Shared/LikemindedDesignSystem.swift");
  assert.match(buttons, /foregroundStyle\(isEnabled \? LMColor\.onAccent : LMColor\.inkPrimary\)/);
  assert.match(buttons, /isEnabled \? Color\.clear : LMColor\.hairline/);
  assert.match(mac, /Open your circle/);
  assert.match(mac, /\.disabled\(appState\.placement\?\.placement == nil\)/);
  assert.match(mac, /--likeminded-profile-onboarding-step/);
});

test("P2 monogram stacks keep readable spacing at AX1", () => {
  const hero = read("apps/ios-macos/Sources/LikemindedApp/Views/CommunitiesPrototypeView.swift");
  const card = read("apps/ios-macos/Sources/LikemindedApp/Views/CircleCard.swift");
  const avatar = read("apps/ios-macos/Sources/Shared/LikemindedDesignSystem.swift");
  const macCircles = read("apps/ios-macos/Sources/LikemindedMac/MacCirclesRoomView.swift");
  assert.match(hero, /LMAttendeeStack\(names: \["Priya Shah", "Gurusharan Gupta", "Meera Iyer", "Arjun Nair"\]\)/);
  assert.match(card, /LMAttendeeStack\(names: \["Priya Shah", "Gurusharan Gupta", "Meera Iyer"\]\)/);
  assert.match(avatar, /dynamicTypeSize\.isAccessibilitySize \? 6 : LMAttendeeStackMetrics\.spacing/);
  assert.match(avatar, /size: max\(LikemindedTypography\.minimumPointSize, size \* 0\.36\)/);
  assert.doesNotMatch(hero, /HStack\(spacing: -10\)/);
  assert.match(macCircles, /LMAttendeeStack\(names:/);
  assert.doesNotMatch(macCircles, /DoodleCircleMark/);
});

test("iOS chat bubbles wrap instead of clipping at AX1", () => {
  const chat = read("apps/ios-macos/Sources/LikemindedApp/Views/SoulmateView.swift");
  assert.match(chat, /fixedSize\(horizontal: false, vertical: true\)/);
  assert.doesNotMatch(chat, /frame\(maxWidth: 260/);
  assert.match(chat, /defaultScrollAnchor\(\.bottom\)/);
});

test("macOS profile signals uses What you care about", () => {
  const data = read("apps/ios-macos/Sources/LikemindedMac/MacPrototypeData.swift");
  assert.match(data, /case \.profileSignals: "What you care about"/);
  assert.doesNotMatch(data, /Your personality signals/);
});

test("iOS empty profile shows the two-minute invitation above the fold", () => {
  const profile = read("apps/ios-macos/Sources/LikemindedApp/Views/ProfilePrototypeView.swift");
  assert.match(profile, /Introduce yourself in two minutes/);
  assert.match(profile, /Record voice intro/);
  const emptyCard = profile.slice(profile.indexOf("private struct ProfileVoiceEmptyCard"));
  assert.doesNotMatch(emptyCard.slice(0, 900), /VoiceListeningCard\(\)/);
});

test("macOS community members search stays fully visible", () => {
  const mac = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  assert.match(mac, /TextField\("Search members", text: \$memberSearch\)/);
  assert.match(mac, /frame\(maxWidth: \.infinity, minHeight: 44\)/);
});

test("iOS Circles AX1 and recap keep last controls clear of chrome", () => {
  const container = read("apps/ios-macos/Sources/LikemindedApp/Views/Shared/PrototypeComponents.swift");
  const recap = read("apps/ios-macos/Sources/LikemindedApp/Views/MeetView.swift");
  assert.match(container, /dynamicTypeSize\.isAccessibilitySize \? 56 : 0/);
  assert.match(container, /safeAreaPadding\(\.top, 4\)/);
  assert.match(recap, /safeAreaPadding\(\.bottom, 28\)/);
});

test("iOS Circles AX1 chips and meta keep full words", () => {
  const card = read("apps/ios-macos/Sources/LikemindedApp/Views/CircleCard.swift");
  const chip = read("apps/ios-macos/Sources/Shared/LikemindedDesignSystem.swift");
  const chipBody = chip.slice(chip.indexOf("struct LMChip:"), chip.indexOf("struct LMMonogramAvatar"));
  assert.match(card, /FlowLayout\(spacing: 6\)/);
  assert.match(card, /dynamicTypeSize\.isAccessibilitySize/);
  assert.match(card, /Bi-weekly · \\\(show\.members\) members/);
  assert.match(card, /fixedSize\(horizontal: false, vertical: true\)/);
  assert.doesNotMatch(card, /Bi-weekly · \\\(show\.members\) members"[\s\S]{0,160}lineLimit\(1\)/);
  assert.match(chipBody, /lineLimit\(1\)/);
  assert.match(chipBody, /fixedSize\(horizontal: true, vertical: false\)/);
  assert.doesNotMatch(chipBody, /lineLimit\(2\)/);
});

test("macOS notifications keep the last Activity row unclipped", () => {
  const mac = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  assert.match(mac, /activityRow\(item\)/);
  assert.match(mac, /padding\(\.bottom, 36\)/);
  assert.match(mac, /mac-activity-end/);
});

test("macOS Circles and Communities keep secondary copy untruncated", () => {
  const circles = read("apps/ios-macos/Sources/LikemindedMac/MacCirclesRoomView.swift");
  const mac = read("apps/ios-macos/Sources/LikemindedMac/MacScreens.swift");
  assert.match(circles, /Ask for a placement refresh when the circle feels off\./);
  assert.match(circles, /fixedSize\(horizontal: false, vertical: true\)/);
  assert.doesNotMatch(circles, /when the circl\.\.\./);
  assert.match(mac, /padding\(\.trailing, 72\)/);
});
