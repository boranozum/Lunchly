// Notification texts (TR/EN), matching the samples on the onboarding screen.

export type Job = {
  id: number;
  kind: "poll_open" | "menu_reminder" | "vote_nudge" | "admin_nudge" | "result" | "rating";
  poll_id: number;
  group_id: string;
  group_name: string;
  outcome: "cafeteria" | "outside" | "no_decision" | null;
  place_name: string | null;
  walk_minutes: number | null;
  drive_minutes: number | null;
  travel_mode: "walk" | "drive" | null;
  going: number;
  closes_local: string;
  nudge_minutes: number;
  /// Display name of the admin who nudged (admin_nudge, F-27).
  nudged_by_name: string | null;
  recipients: { token: string; platform: "android" | "ios"; locale: string }[];
};

export type Text = { title: string; body: string };

/// "6 dk yürüme" / "8 dk araba", or nothing when the time is unknown.
function travelText(job: Job, en: boolean): string[] {
  const drive = job.travel_mode === "drive" ||
    (job.travel_mode == null && job.walk_minutes == null && job.drive_minutes != null);
  const minutes = drive ? job.drive_minutes : job.walk_minutes;
  if (minutes == null) return drive ? [en ? "By car" : "Arabayla"] : [];
  if (drive) return [en ? `${minutes} min drive` : `${minutes} dk araba`];
  return [en ? `${minutes} min walk` : `${minutes} dk yürüme`];
}

/// The title carries the group name too: someone can be in several groups.
export function messageFor(job: Job, locale: string): Text {
  const en = locale === "en";
  const t = (title: string, body: string): Text => ({
    title: `${title} · ${job.group_name}`,
    body,
  });

  switch (job.kind) {
    case "poll_open":
      return en
        ? t("Poll is open", `Cafeteria or outside? Vote by ${job.closes_local}.`)
        // No case suffix after the time: it would change with the hour
        // (11:45’e, 12:00’ye, 11:30’a).
        : t("Anket açıldı", `Yemekhane mi, dışarı mı? Son oy saati ${job.closes_local}.`);
    case "menu_reminder":
      return en
        ? t("No menu yet", "Has anyone seen today's menu?")
        : t("Menü henüz yok", "Bugünkü menüyü gören var mı?");
    case "vote_nudge":
      return en
        ? t("Waiting for your vote", `${job.nudge_minutes} minutes until the poll closes.`)
        : t("Oyunu bekliyoruz", `Kapanışa ${job.nudge_minutes} dakika kaldı.`);
    case "admin_nudge": {
      const who = job.nudged_by_name;
      return en
        ? t(who ? `${who} nudged you` : "You've been nudged",
          `You haven't voted yet. Voting closes at ${job.closes_local}.`)
        : t(who ? `${who} seni dürttü` : "Dürtüldün",
          `Henüz oy vermedin. Son oy saati ${job.closes_local}.`);
    }
    case "rating":
      return en
        ? t(`How was ${job.place_name ?? "lunch"}?`, "Tap to rate it 👍 or 👎.")
        : t(`${job.place_name ?? "Öğle yemeği"} nasıldı?`, "Dokun, 👍 ya da 👎 ile değerlendir.");
    case "result": {
      if (job.outcome === "outside" && job.place_name) {
        const walk = travelText(job, en);
        const going = job.going > 0
          ? [en ? `${job.going} going` : `${job.going} kişi gidiyor`]
          : [];
        return t(
          en ? `Today: ${job.place_name}` : `Bugün: ${job.place_name}`,
          [...walk, ...going].join(" · ") || (en ? "Enjoy!" : "Afiyet olsun!"),
        );
      }
      if (job.outcome === "outside") {
        return en
          ? t("Today: outside", "Enjoy!")
          : t("Bugün: dışarı", "Afiyet olsun!");
      }
      if (job.outcome === "cafeteria") {
        return en
          ? t("Today: cafeteria", "Enjoy!")
          : t("Bugün: yemekhane", "Afiyet olsun!");
      }
      return en
        ? t("No decision today", "Nobody voted.")
        : t("Bugün karar çıkmadı", "Kimse oy vermedi.");
    }
  }
}
