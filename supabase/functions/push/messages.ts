// Notification texts (TR/EN), matching the samples on the onboarding screen.

export type Job = {
  id: number;
  kind:
    | "poll_open"
    | "menu_reminder"
    | "vote_nudge"
    | "admin_nudge"
    | "result"
    | "rating"
    | "car_driver"
    | "car_seated"
    | "car_reseat"
    | "car_new_driver"
    | "car_cafeteria";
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
  /// Set when not enough cars turned the day into cafeteria (F-35).
  fallback?: "not_enough_cars" | null;
  fallback_place_name?: string | null;
  fallback_going?: number | null;
  fallback_seats?: number | null;
  /// Per-person car pushes: rule/days (car_driver), driver/seat (car_seated),
  /// driver (car_reseat, car_new_driver).
  payload?: { rule?: string; days?: number | null; driver?: string; seat?: string };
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
        ? t(`How was ${job.place_name ?? "lunch"}?`, "Tap to rate it 1–5 stars.")
        : t(`${job.place_name ?? "Öğle yemeği"} nasıldı?`, "Dokun, 1–5 yıldızla değerlendir.");
    case "car_driver": {
      const p = job.payload ?? {};
      const place = job.place_name ?? (en ? "Lunch" : "Öğle yemeği");
      // No reason when every car was needed (only_cars).
      const why = p.rule === "last_drove"
        ? p.days == null
          ? (en ? "You haven't driven yet." : "Daha önce hiç almadın.")
          : (en ? `You last drove ${p.days} days ago.` : `En son ${p.days} gün önce almıştın.`)
        : p.rule === "fewest_drives"
        ? (en ? "You've driven the least." : "En az sen almışsın.")
        : p.rule === "random"
        ? (en ? "Picked by draw." : "Kurayla seçildin.")
        : "";
      return en
        ? t("You're driving today", `${place}. ${why}`.trim())
        : t("Bugün arabayı sen alıyorsun", `${place}. ${why}`.trim());
    }
    case "car_seated": {
      const p = job.payload ?? {};
      const key = (p.seat ?? "back") as "front" | "middle" | "back";
      const seat = en
        ? { front: "Front seat", middle: "Middle row", back: "Back seat" }[key]
        : { front: "Ön koltuk", middle: "Orta sıra", back: "Arka koltuk" }[key];
      // No case suffix after the name: it would change with the name.
      return en
        ? t(`You're in ${p.driver}'s car`, `${seat}. We're heading out.`)
        : t(`Arabadaki yerin hazır: ${p.driver}`, `${seat}. Yola çıkıyoruz.`);
    }
    case "car_reseat":
      return en
        ? t("Pick your seat again", `${job.payload?.driver ?? "The driver"} can't bring the car today.`)
        : t("Koltuğunu yeniden seç", `${job.payload?.driver ?? "Sürücü"} bugün arabayı alamıyor.`);
    case "car_new_driver":
      return en
        ? t("You're driving now", `${job.payload?.driver ?? "A driver"} can't bring the car today.`)
        : t("Arabayı artık sen alıyorsun", `${job.payload?.driver ?? "Bir sürücü"} bugün arabayı alamıyor.`);
    case "car_cafeteria":
      return en
        ? t("Cafeteria today", "Not enough cars left. Enjoy!")
        : t("Bugün yemekhanedeyiz", "Yeterli araba kalmadı. Afiyet olsun!");
    case "result": {
      if (job.fallback === "not_enough_cars") {
        const place = job.fallback_place_name;
        const body = job.fallback_going != null && job.fallback_seats != null
          ? en
            ? `Not enough cars${place ? ` for ${place}` : ""}: ${job.fallback_going} going, ${job.fallback_seats} seats.`
            : `Arabalar yetmedi${place ? ` (${place})` : ""}: ${job.fallback_going} kişi, ${job.fallback_seats} koltuk.`
          : en ? "Not enough cars." : "Arabalar yetmedi.";
        return en ? t("Today: cafeteria", body) : t("Bugün: yemekhane", body);
      }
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
