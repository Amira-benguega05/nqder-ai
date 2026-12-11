# PR-04 · Trust rules and product wording

Owner: M5 with M2/M6 · Freeze by: H1 · Goes to: M2 (backend states), M3/M4 (UI copy), M6 (tests)

Five evidence states, one expiry rule and three fixed texts (consent, AI label, non-certification). All values are **Proposals** for the pilot. Arabic text: **to validate** by a native speaker.

## Evidence states and public labels

| State (API) | Public label FR | Public label EN | Can satisfy an essential need? |
| --- | --- | --- | --- |
| unknown | Information inconnue | Unknown | No |
| reported | Signalé, à confirmer | Reported, needs confirmation | No |
| verified_available / verified_unavailable | Vérifié le [date] | Verified on [date] | Yes, compared with the user's value |
| conflicting / stale | À revérifier | Needs recheck | No |
| not_applicable | Sans objet : [raison] | Not applicable: [reason] | No, never automatically |

Match labels: **Correspond à vos besoins documentés** · **À confirmer** · **Incompatible**. Always shown as text with reasons, never by colour alone.

## Freshness policy (pilot values)

- Physical checks (the eight features) stay verified for **90 days** after `reviewedAt`.
- Quiet-hours notes expire after **30 days**.
- A new credible conflicting report moves the feature to `conflicting` at once, before any moderator acts.
- The venue page shows "last verified" and "last reported" as two separate dates.
- "Independent verification" means a reviewer who is not the owner. It is not a legal inspection.

## Photo and review consent (shown before upload)

- **FR:** J'autorise Nqder AI à analyser cette photo et ce texte, et à les afficher sur la fiche du lieu après vérification. La photo ne montre ni visage, ni plaque d'immatriculation, ni information privée. Je peux demander leur suppression à tout moment.
- **AR:** أوافق على أن يحلل Nqder AI هذه الصورة وهذا النص، وأن يعرضهما في صفحة المكان بعد التحقق. لا تُظهر الصورة وجوهًا أو لوحات ترقيم أو معلومات خاصة. يمكنني طلب حذفهما في أي وقت.
- **EN:** I allow Nqder AI to analyse this photo and text and to show them on the venue page after verification. The photo shows no faces, number plates or private details. I can ask for their removal at any time.

## AI output label (on every AI observation)

- **FR:** Suggestion de l'IA — non vérifiée. Un modérateur doit la confirmer.
- **AR:** اقتراح من الذكاء الاصطناعي — غير مُتحقَّق منه. يجب أن يؤكده مشرف.
- **EN:** AI suggestion — not verified. A moderator must confirm it.

## Non-certification statement (venue page footer, owner checklist, recognition)

- **FR:** Nqder AI n'est ni une certification d'accessibilité ni un contrôle de conformité réglementaire. Chaque information indique sa source, sa date et son état de vérification.
- **AR:** Nqder AI ليس شهادة إتاحة ولا فحصًا للمطابقة مع القوانين. تُعرض كل معلومة مع مصدرها وتاريخها وحالة التحقق منها.
- **EN:** Nqder AI is not an accessibility certification or a legal compliance check. Every item shows its source, date and verification state.

## Recognition scope

Recognition lists only the criteria that passed, with their dates, and ends when the evidence expires.

- Issued by the backend after moderator verification; owners cannot request, edit or buy it.
- Revoked automatically when any listed criterion becomes conflicting or stale.
- Payment never changes ranking, stars, match result or verified state.
- Template (FR): **Vérifié par un modérateur indépendant le [date] pour : [critère] ([valeur]). Valable jusqu'au [date].**
- Example: "Vérifié par un modérateur indépendant le 11 décembre 2026 pour : entrée sans marche, porte 82 cm. Valable jusqu'au 11 mars 2027."
