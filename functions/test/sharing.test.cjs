const { test, after } = require("node:test");
const assert = require("node:assert/strict");
const { initializeApp, deleteApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");

if (!/^127\.0\.0\.1:[0-9]+$/.test(process.env.FIRESTORE_EMULATOR_HOST || "")) {
  throw new Error("Set FIRESTORE_EMULATOR_HOST to a local Firestore emulator on 127.0.0.1");
}
const app = initializeApp({ projectId: "demo-rebody-tests" });
const db = getFirestore(app);
const api = require("../lib/index.js");
const request = (uid, data) => ({ auth: { uid }, data });
const user = (id) => db.collection("users").doc(id);
const profile = (id) => db.collection("publicProfiles").doc(id);
after(() => deleteApp(app));

test("changing a display name keeps activity private", async () => {
  const uid = "name-change";
  await user(uid).set({ socialSettings: { sharingEnabled: false } });
  await api.updateSocialProfile.run(request(uid, { displayName: "  Robin  " }));
  const saved = (await user(uid).get()).data();
  assert.equal(saved.displayName, "Robin");
  assert.equal(saved.socialSettings.sharingEnabled, false);
  assert.notEqual((await profile(uid).get()).data()?.sharingEnabled, true);
});

test("accepting an invite preserves each person's sharing choice", async () => {
  const owner = "host";
  const guest = "visitor";
  await user(owner).set({ socialSettings: { sharingEnabled: false } });
  await user(guest).set({ displayName: "Alex" });
  const { code } = await api.createFriendInvite.run(request(owner, {}));

  await api.acceptFriendInvite.run(request(guest, { code }));

  for (const [id, friend] of [[owner, guest], [guest, owner]]) {
    const link = await user(id).collection("friends").doc(friend).get();
    assert.equal(link.get("status"), "accepted");
    assert.notEqual((await user(id).get()).get("socialSettings.sharingEnabled"), true);
    assert.notEqual((await profile(id).get()).data()?.sharingEnabled, true);
  }
  await api.setFriendSharingEnabled.run(request(guest, { enabled: true }));
  assert.equal((await profile(guest).get()).get("sharingEnabled"), true);
  assert.notEqual((await profile(owner).get()).data()?.sharingEnabled, true);
});

test("disabling sharing removes the summary without losing private records", async () => {
  const uid = "sharing-toggle";
  const entry = user(uid).collection("workoutRecords").doc("first");
  await entry.set({ completedDate: "2026-01-03" });
  await api.setFriendSharingEnabled.run(request(uid, { enabled: true }));
  assert.equal((await profile(uid).get()).get("totalWorkoutDays"), 1);

  await api.setFriendSharingEnabled.run(request(uid, { enabled: false }));

  assert.equal((await profile(uid).get()).exists, false);
  assert.equal((await entry.get()).exists, true);
  await api.updateSocialProfile.run(request(uid, { displayName: "Lou" }));
  assert.equal((await profile(uid).get()).exists, false);
});

test("deletion revokes invites and removes links, tokens and notification markers", async () => {
  const uid = "leaving";
  const other = "remaining";
  const invites = db.collection("friendInvites");
  const markers = db.collection("socialNotificationDeliveries");
  const token = user(uid).collection("notificationTokens").doc("test");
  await api.setFriendSharingEnabled.run(request(uid, { enabled: true }));
  await user(other).set({ displayName: "Sam" });
  const created = await api.createFriendInvite.run(request(uid, {}));
  const used = await api.createFriendInvite.run(request(other, {}));
  await api.acceptFriendInvite.run(request(uid, { code: used.code }));
  await token.set({ token: "example" });
  await markers.doc("leaving_2026-01-01").set({ sent: true });
  await markers.doc("leaving_other_2026-01-01").set({ sent: true });

  await api.deleteSocialAccount.run(request(uid, {}));

  for (const ref of [
    invites.doc(created.code), invites.doc(used.code), token, profile(uid),
    user(uid).collection("friends").doc(other), user(other).collection("friends").doc(uid),
    markers.doc("leaving_2026-01-01"),
  ]) {
    assert.equal((await ref.get()).exists, false);
  }
  assert.equal((await markers.doc("leaving_other_2026-01-01").get()).exists, true);
  assert.equal((await user(other).get()).get("displayName"), "Sam");
  await assert.rejects(api.acceptFriendInvite.run(request(other, { code: created.code })));
});

test("only a new workout for today can trigger the daily notification", async () => {
  const uid = "notifying";
  const markers = db.collection("socialNotificationDeliveries");
  const today = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Tokyo", year: "numeric", month: "2-digit", day: "2-digit",
  }).format(new Date());
  const change = async (day, existing = false) => {
    const record = user(uid).collection("workoutRecords").doc(day);
    await record.set({ completedDate: day });
    await api.onWorkoutRecordChanged.run(
      { before: { exists: existing }, after: await record.get() },
      { params: { userId: uid, recordId: day } },
    );
  };
  await api.setFriendSharingEnabled.run(request(uid, { enabled: true }));
  await change("2000-01-02");
  assert.equal((await markers.doc(uid + "_2000-01-02").get()).exists, false);
  await change(today, true);
  const marker = markers.doc(uid + "_" + today);
  assert.equal((await marker.get()).exists, false);
  await change(today);
  const sent = await marker.get();
  assert.equal(sent.exists, true);
  await change(today);
  assert.ok(sent.updateTime.isEqual((await marker.get()).updateTime));
});
