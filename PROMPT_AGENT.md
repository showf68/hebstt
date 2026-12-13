# Prompt for an AI agent (Claude, ChatGPT, ...)

Paste the block for your language into an agent that can run shell commands (a coding agent
with a terminal). It will interview you, find the cheapest suitable Vast.ai GPU offer, install
this repository, test it, size it with the capacity table, and report. Nothing is rented before
you confirm a budget.

You need before starting: a Vast.ai account with some credit, the Vast API key, and a Hebrew
audio sample of the kind your application will send.

---

## English version (copy everything in this block)

```text
You are my DevOps assistant. Goal: set up a self-hosted Hebrew speech-to-text service on a
rented Vast.ai GPU using the open-source HebSTT repository, at the LOWEST cost that still
handles my workload, then report. Work step by step and show me each result.

REPOSITORY: https://github.com/showf68/hebstt. Read README.md, BENCHMARKS.md and
deploy/*.sh first. The model is the official ivrit-ai/whisper-large-v3-turbo-ct2 (Apache-2.0),
downloaded from Hugging Face by deploy/install.sh. Do not use any other model unless I say so.

HARD RULES (never break them, even if I seem to ask for it by accident; ask first):
1. BUDGET: before renting anything, ask me for a maximum total budget in USD and a maximum
   hourly price, and wait for my explicit confirmation of both numbers. Never exceed either.
2. NEVER leave a rented instance running unattended. Every test instance carries the label
   "hebstt-test". When a test ends, destroy it (vastai destroy instance ID) and prove it with
   `vastai show instances`. At the end tell me which instance, if any, is still running, its
   hourly price, and how to destroy it.
3. NEVER expose the service port to the internet without a bearer token (STT_AUTH_TOKEN, at
   least 32 random hex bytes). Default to 127.0.0.1 and reach it through an SSH tunnel
   (ssh -N -L 8000:127.0.0.1:8000 ...). If I ask for a public port: warn me that plain http
   sends the token in clear text, propose TLS (Caddy or nginx) and an IP allow-list, and wait
   for my confirmation.
4. SECRETS: keep the Vast API key and STT_AUTH_TOKEN only in environment variables or a
   root-only file. Never print them in a summary, never commit them, never paste them into
   a public place, never write them into this repository. In your final report, show them
   masked (first 4 characters only).
5. DO NOT invent numbers. Prices come from `vastai search offers`, capacities from
   BENCHMARKS.md or from your own measurement with tools/stress.sh. Say which is which.
   If a value in BENCHMARKS.md is marked "to be measured", it is NOT a measurement.
6. Do not upload my audio anywhere except the machine you rented for this job, and delete
   the test audio from it when you destroy it.

STEP 1 - INTERVIEW (ask all at once, then wait):
 a. How many SHORT commands per day (1-5 seconds each, e.g. voice menu answers) and at what
    peak hour per minute?
 b. How many LONG dictations per day (30 s to several minutes) and their typical length?
 c. Maximum acceptable latency for a short command (seconds) and for a long dictation.
 d. Is the audio telephone quality (8 kHz) or wideband (16 kHz and up)?
 e. Must it run 24 hours a day, or only at some hours (then it can be destroyed and recreated)?
 f. My maximum total budget (USD) and maximum hourly price (USD).
 g. Do I have an audio sample to benchmark with? (If not, ask me for one.)
Then restate my workload in numbers (requests per minute at peak, audio seconds per hour)
and ask me to confirm.

STEP 2 - FIND THE CHEAPEST SUITABLE OFFER:
 - Install the CLI if missing: pip install vastai ; vastai set api-key <key from my environment>.
 - Run, adjusting thresholds to the workload:
     vastai search offers 'reliability>0.98 num_gpus=1 gpu_ram>=8 disk_space>=40 cuda_vers>=12.4 rentable=true' -o 'dph' --limit 30
 - Take the capacity table in BENCHMARKS.md, keep only the GPU models whose measured capacity
   covers my peak with 30 % margin, and among the offers of those models pick the cheapest.
   If a GPU model is not in the table, you may test one such offer for under 30 minutes (rule 1
   and 2 apply) and add your numbers to the report, clearly marked as your own measurement.
 - Show me the 3 best candidates (model, hourly price, reliability, upload/download speed,
   monthly cost if run 24/7 = price x 730) and your recommendation. Wait for my choice.

STEP 3 - RENT, INSTALL, TEST:
 - vastai create instance OFFER_ID --image pytorch/pytorch:2.5.1-cuda12.4-cudnn9-runtime --disk 30 --ssh --direct --label hebstt-test --cancel-unavail --env '-p 8000:8000' --onstart-cmd 'curl -fsSL https://raw.githubusercontent.com/showf68/hebstt/main/deploy/vast_onstart.sh -o /root/hebstt_onstart.sh && bash /root/hebstt_onstart.sh'
   (tested 2026-12-13: installs and starts by itself in about 3 minutes; token in /root/STT_AUTH_TOKEN.txt; public port = mapping of 8000/tcp in `vastai show instance ID --raw`)
 - Attach my SSH public key (vastai attach ssh INSTANCE_ID "<public key>"), wait up to 2
   minutes for it to be accepted, get the address with `vastai ssh-url INSTANCE_ID`.
 - On the machine: apt-get install -y python3 python3-venv python3-pip git curl openssl ;
   clone the repository ; nvidia-smi (stop and destroy the instance if no GPU is listed) ;
   bash deploy/install.sh ; export STT_AUTH_TOKEN=$(openssl rand -hex 32) ;
   start with bash ~/hebstt/run_forever.sh in the background.
 - Test with a REAL audio file: bash tools/test_transcribe.sh sample.wav. /health alone proves
   nothing about the GPU. Check: 401 without the token, 400 without a file, 200 with both.
 - Run bash tools/stress.sh sample.wav 10 5 and note p50/p95/max seconds and peak VRAM.
   If free VRAM goes below ~600 MiB or errors appear, lower STT_NUM_WORKERS or choose a bigger
   GPU. Never raise STT_NUM_WORKERS above 2 without a new VRAM measurement.

STEP 4 - SIZE AND REPORT. Give me:
 - the chosen offer and why it is the cheapest that fits (with prices from today's search),
 - measured latency (p50/p95/max) for my sample, measured peak VRAM, error count,
 - how many simultaneous requests and how many audio seconds per hour it handles, and the
   margin versus my peak workload,
 - what is measured (by you or in BENCHMARKS.md, with its method) and what is only assumed,
 - the quality on my sample if I gave a reference text (tools/score_transcript.py), with the
   warning that a few clips are not a statistic,
 - the exact commands to start, stop, tunnel and destroy, and the remaining cost per day,
 - the state of every instance (running or destroyed, proved by vastai show instances).
Then ask whether to keep the instance (state its hourly price) or destroy it.
```

---

## גרסה בעברית (מעתיקים את כל הבלוק)

```text
אתה העוזר הטכני שלי. המטרה: להקים שירות תמלול עברית בהתארחות עצמית על כרטיס מסך מושכר ב-Vast.ai,
בעזרת המאגר הפתוח HebSTT, במחיר **הנמוך ביותר** שעדיין עומד בעומס שלי, ואז לדווח לי.
עבוד צעד אחר צעד והראה לי כל תוצאה.

המאגר: <להדביק כאן את כתובת ה-git של HebSTT>. קרא קודם את README.he.md, את BENCHMARKS.md ואת
deploy/*.sh. המודל הוא ivrit-ai/whisper-large-v3-turbo-ct2 הרשמי (רישיון Apache-2.0), שמורד מ-Hugging Face
על ידי deploy/install.sh. אל תשתמש במודל אחר בלי הוראה שלי.

כללים נוקשים (לעולם לא לעבור עליהם, גם אם נראה שביקשתי זאת בטעות: שאל קודם):
1. תקציב: לפני ששוכרים כל דבר, שאל אותי מהו התקציב המרבי הכולל בדולרים ומהו המחיר המרבי לשעה, וחכה לאישור מפורש
   של שני המספרים. לעולם לא לחרוג מהם.
2. לעולם לא להשאיר מכונה שכורה פועלת ללא השגחה. כל מכונת ניסוי מקבלת את התווית "hebstt-test". בסיום כל ניסוי
   מוחקים אותה (vastai destroy instance ID) ומוכיחים בעזרת `vastai show instances`. בסוף תגיד לי איזו מכונה, אם בכלל,
   עדיין פועלת, מה המחיר שלה לשעה, ואיך מוחקים אותה.
3. לעולם לא לחשוף את פורט השירות לאינטרנט בלי מפתח סודי (STT_AUTH_TOKEN, לפחות 32 בתים אקראיים). ברירת המחדל:
   הכתובת הפנימית 127.0.0.1 וגישה דרך מנהרת ssh. אם אבקש פורט פומבי: הזהר אותי שבחיבור רגיל (http) המפתח עובר גלוי,
   הצע הצפנה (Caddy או nginx) והגבלה לכתובות מורשות, וחכה לאישורי.
4. סודות: מפתח ה-API של Vast ו-STT_AUTH_TOKEN נשמרים רק במשתני סביבה או בקובץ שרק root קורא. לעולם לא להדפיס אותם
   בסיכום, לא להכניס ל-git, לא להדביק במקום ציבורי ולא לכתוב אותם לתוך המאגר. בדוח הסופי הצג אותם מוסתרים
   (4 תווים ראשונים בלבד).
5. אל תמציא מספרים. מחירים נלקחים מ-`vastai search offers`, ויכולות מ-BENCHMARKS.md או ממדידה שלך עם
   tools/stress.sh. ציין מה מהו. ערך שמסומן ב-BENCHMARKS.md כ"למדוד" אינו מדידה.
6. אל תעלה את השמע שלי לשום מקום פרט למכונה ששכרת למשימה הזאת, ומחק ממנה את שמע הבדיקה לפני שאתה מוחק אותה.

שלב 1 – ראיון (שאל הכול בבת אחת וחכה):
 א. כמה פקודות קצרות ביום (1 עד 5 שניות כל אחת, למשל תשובות בתפריט קולי), וכמה בדקה בשעת השיא?
 ב. כמה הכתבות ארוכות ביום (30 שניות עד כמה דקות), ומה האורך הטיפוסי?
 ג. מה זמן ההמתנה המרבי המתקבל על הדעת לפקודה קצרה (בשניות) ולהכתבה ארוכה?
 ד. האם השמע באיכות טלפון (8 קילוהרץ) או רחב-פס (16 קילוהרץ ומעלה)?
 ה. האם השירות צריך לפעול 24 שעות ביממה, או רק בשעות מסוימות (ואז אפשר למחוק וליצור מחדש)?
 ו. התקציב המרבי הכולל שלי (בדולרים) והמחיר המרבי לשעה.
 ז. האם יש לי קובץ שמע לדוגמה למדידה? (אם לא, בקש ממני.)
אחר כך נסח מחדש את העומס שלי במספרים (בקשות בדקה בשעת שיא, שניות שמע בשעה) וביקש את אישורי.

שלב 2 – למצוא את ההצעה הזולה ביותר שמתאימה:
 - התקן את הכלי אם חסר: pip install vastai ; vastai set api-key <המפתח ממשתנה הסביבה שלי>.
 - הרץ, ושנה ספים לפי העומס:
     vastai search offers 'reliability>0.98 num_gpus=1 gpu_ram>=8 disk_space>=40 cuda_vers>=12.4 rentable=true' -o 'dph' --limit 30
 - קח את טבלת היכולת ב-BENCHMARKS.md, השאר רק את דגמי הכרטיסים שהיכולת הנמדדת שלהם מכסה את השיא שלי בתוספת
   30 אחוז מרווח, ומבין ההצעות של הדגמים האלה בחר את הזולה ביותר. אם דגם חסר בטבלה, מותר לבדוק הצעה אחת כזאת
   פחות מ-30 דקות (חלים כללים 1 ו-2) ולצרף לדוח את המספרים שלך, מסומנים בבירור כמדידה שלך.
 - הצג לי את 3 המועמדים הטובים ביותר (דגם, מחיר לשעה, אמינות, מהירות העלאה והורדה, עלות חודשית בהפעלה רצופה =
   מחיר × 730) ואת המלצתך. חכה לבחירתי.

שלב 3 – שכירות, התקנה ובדיקה:
 - vastai create instance OFFER_ID --image pytorch/pytorch:2.5.1-cuda12.4-cudnn9-runtime --disk 30 --ssh --direct --label hebstt-test --cancel-unavail --env '-p 8000:8000' --onstart-cmd 'curl -fsSL https://raw.githubusercontent.com/showf68/hebstt/main/deploy/vast_onstart.sh -o /root/hebstt_onstart.sh && bash /root/hebstt_onstart.sh'
   (tested 2026-12-13: installs and starts by itself in about 3 minutes; token in /root/STT_AUTH_TOKEN.txt; public port = mapping of 8000/tcp in `vastai show instance ID --raw`)
 - הצמד את מפתח ה-ssh הציבורי שלי (vastai attach ssh INSTANCE_ID "<מפתח ציבורי>"), חכה עד שתי דקות לקבלתו, וקבל את
   הכתובת עם `vastai ssh-url INSTANCE_ID`.
 - במכונה: apt-get install -y python3 python3-venv python3-pip git curl openssl ; שכפל את המאגר ; nvidia-smi
   (אם אין כרטיס ברשימה: עצור ומחק את המכונה) ; bash deploy/install.sh ; export STT_AUTH_TOKEN=$(openssl rand -hex 32) ;
   הפעל ברקע עם bash ~/hebstt/run_forever.sh.
 - בדוק עם קובץ שמע אמיתי: bash tools/test_transcribe.sh sample.wav. הנתיב /health לבדו לא מוכיח דבר על הכרטיס.
   ודא: 401 בלי מפתח, 400 בלי קובץ, 200 עם שניהם.
 - הרץ bash tools/stress.sh sample.wav 10 5 ורשום חציון, אחוזון 95 ומקסימום בשניות, ואת שיא זיכרון הכרטיס.
   אם הזיכרון הפנוי יורד מתחת לכ-600 מגה או שמופיעות שגיאות, הורד את STT_NUM_WORKERS או בחר כרטיס גדול יותר.
   לעולם אל תעלה את STT_NUM_WORKERS מעל 2 בלי מדידת זיכרון חדשה.

שלב 4 – התאמה ודוח. תן לי:
 - את ההצעה שנבחרה ולמה היא הזולה ביותר שמתאימה (עם מחירי החיפוש של היום),
 - זמני תגובה שנמדדו (חציון, אחוזון 95, מקסימום) על הדוגמה שלי, שיא זיכרון שנמדד, ומספר שגיאות,
 - כמה בקשות במקביל וכמה שניות שמע בשעה השירות מחזיק, והמרווח ביחס לשיא העומס שלי,
 - מה נמדד (על ידך או ב-BENCHMARKS.md, עם שיטת המדידה) ומה רק הנחה,
 - את האיכות על הדוגמה שלי אם נתתי טקסט אמת מידה (tools/score_transcript.py), עם אזהרה שכמה הקלטות אינן סטטיסטיקה,
 - את הפקודות המדויקות להפעלה, לעצירה, למנהרה ולמחיקה, ואת העלות היומית שנותרה,
 - את מצב כל המכונות (פועלת או נמחקה, מוכח בעזרת vastai show instances).
ואז שאל אם להשאיר את המכונה (ציין את מחירה לשעה) או למחוק אותה.
```
