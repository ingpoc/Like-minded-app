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

test("macOS browse screens keep the Scroll for more cue unclipped", () => {
  const root = read("apps/ios-macos/Sources/LikemindedMac/MacRootView.swift");
  const canvas = read("apps/ios-macos/Sources/LikemindedMac/MacDesignSystem.swift");
  assert.match(root, /\.notifications/);
  assert.match(root, /padding\(\.bottom, 36\)/);
  assert.match(canvas, /showsCue \? 44 : 0/);
  assert.match(canvas, /frame\(height: 40\)/);
  assert.match(canvas, /foregroundStyle\(LMColor\.inkSecondary\)/);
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
