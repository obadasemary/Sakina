#!/usr/bin/env python3
"""Build Sakina's adhkar and Quran page content, and the page a person reviews it on."""

from __future__ import annotations

import argparse
import difflib
import hashlib
import html
import json
import re
import sys
import unicodedata
from dataclasses import dataclass, field, replace
from pathlib import Path

PINNED = {
    "hisn": "b30a448ef40184b0422c40bd3c372bf2b25bfb5b0539fd3699e6b4fba9459d80",
    "second": "9e0dd6a10d26ddc0e2b36b94098c287644996c7f81b707f8ad24f1ce40b8c821",
    "quran": "f3268cfe7a400add8a8024fe23368d66f58cc8baa51773fe94e323625c66344b",
    "quran-data": "9e9930c592aaa34b5c7a79ff4e99ffdc782263a266090bfe2c49e4ed4bac4ca4",
}
ORIGINS = {
    "hisn": "https://github.com/asellam/HisnElMuslim (872764c) hisn.json",
    "second": "https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB (39d422f) ar.json",
    "quran": "https://tanzil.net/pub/download/index.php?quranType=simple&outType=txt-2&agree=true",
    "quran-data": "https://tanzil.net/res/text/metadata/quran-data.js",
}

ADHKAR_PATH = "Packages/SakinaKit/Sources/SakinaKit/Resources/adhkar.json"
PAGES_PATH = "Packages/SakinaKit/Sources/SakinaKit/Resources/quran-pages.json"
REVIEW_PATH = "docs/content-review/2026-12-adhkar.html"

HISN_NOTICE = "Adhkar: https://github.com/asellam/HisnElMuslim, Copyright (c) 2021 Abdellah SELLAM, MIT License"
METADATA_NOTICE = (
    "Quran Metadata (ver 1.0), Copyright (C) 2008-2009 Tanzil.info, "
    "License: Creative Commons Attribution 3.0, https://tanzil.net. "
    "Sakina respells six surah names for display."
)

QURAN_PAGE_COUNT = 604
SURAH_COUNT = 114
REMINDER_LETTER_LIMIT = 60


class ContentError(Exception):
    pass


@dataclass(frozen=True)
class Entry:
    slug: str
    citation: tuple[str, ...]
    second: tuple[int | None, ...] = (None,)


@dataclass(frozen=True)
class Chapter:
    set_id: str
    book_title: str
    title: str
    entries: tuple[Entry, ...]


@dataclass(frozen=True)
class Piece:
    slug: str
    text: str
    count: int
    only_after: tuple[str, ...] | None = None
    changes: tuple[str, ...] = ()
    from_quran: bool = False


@dataclass
class Comparison:
    letters: list[tuple[str, str]] = field(default_factory=list)
    conflicts: list[tuple[str, str, str]] = field(default_factory=list)
    missing_here: list[tuple[str, str, str]] = field(default_factory=list)
    missing_there: list[tuple[str, str, str]] = field(default_factory=list)
    spans: list[tuple[int, int]] = field(default_factory=list)


@dataclass(frozen=True)
class Step:
    id: str
    piece: Piece
    source: dict[str, str]
    comparison: Comparison | None


@dataclass(frozen=True)
class BookEntry:
    number: int
    raw_text: str
    raw_count: int
    raw_reference: str
    steps: tuple[Step, ...]
    count_differs: tuple[int, int] | None = None
    second_reference: str | None = None
    reference_differences: tuple[tuple[str, ...], tuple[str, ...]] = ((), ())


@dataclass(frozen=True)
class Point:
    title: str
    steps: tuple[str, ...]
    now: str
    why: str
    proposal: str
    evidence: tuple[tuple[str, str], ...] = ()
    question: str = ""
    marked: tuple[tuple[str, str], ...] = ()
    answer: str = ""
    later: str = ""


COLLECTIONS = {
    "البخاري في الأدب المفرد": "al-Bukhari (al-Adab al-Mufrad)",
    "البخاري مع الفتح": "al-Bukhari",
    "البخاري": "al-Bukhari",
    "مسلم": "Muslim",
    "أبو داود": "Abu Dawud",
    "التّرمذي": "at-Tirmidhi",
    "النسائي في عمل اليوم والليلة": "an-Nasa’i (Amal al-Yawm wal-Laylah)",
    "النسائي": "an-Nasa’i",
    "ابن ماجه": "Ibn Majah",
    "أحمد": "Ahmad",
    "ابن السني في عمل اليوم والليلة": "Ibn as-Sunni",
    "ابن السني": "Ibn as-Sunni",
    "ابن حبان": "Ibn Hibban",
    "الحاكم": "al-Hakim",
    "الطبراني": "at-Tabarani",
}

CITATIONS = {
    "opening": ("أبو داود برقم 3667",),
    "kursi": ("الحاكم 1/ 562",),
    "surahs": ("أبو داود 4/ 322 والتّرمذي 5/ 567",),
    "mulk": ("مسلم 4/ 2088",),
    "bika": ("التّرمذي 5/ 466",),
    "sayyid-istighfar": ("البخاري 7/ 150",),
    "ushhiduka": (
        "أبو داود 4/ 317 والبخاري في الأدب المفرد برقم 1201"
        " والنسائي في عمل اليوم والليلة برقم 9، وابن السني برقم 70",
    ),
    "nimah": (
        "أبو داود 4/ 318، والنسائي في عمل اليوم والليلة برقم 7"
        ' وابن السني برقم 41 وابن حبان "موارد"',
        "رقم 2361",
    ),
    "afini": (
        "أبو داود 4/ 324، وأحمد 5/ 42 والنسائي في عمل اليوم والليلة برقم 22"
        " وابن السني برقم 69 والبخاري في الأدب المفرد",
    ),
    "hasbi": ("ابن السني برقم 71",),
    "afiyah": ("أبو داود وابن ماجه",),
    "alim-ghayb": ("التّرمذي وأبو داود",),
    "bismillah": ("أبو داود 4/ 323 والتّرمذي 5/ 465 وابن ماجه وأحمد",),
    "raditu": (
        "أحمد 4/ 337 والنسائي في عمل اليوم والليلة برقم 4 وابن السني برقم 68"
        " وأبو داود 4/ 418 والتّرمذي 5/ 465",
    ),
    "ya-hayy": ("الحاكم", "1/ 545"),
    "fath": ("أبو داود 4/ 322",),
    "fitrah": ("أحمد 3/ 406 و 407 وابن السني في عمل اليوم والليلة برقم 34",),
    "subhanallah-bihamdih": ("مسلم 4/ 2071",),
    "tahlil-10": ("النسائي في عمل اليوم والليلة برقم 24",),
    "tahlil-100": ("البخاري 4/ 95، ومسلم 4/ 2071",),
    "adada-khalqih": ("مسلم 4/ 2090",),
    "ilm-nafi": ("ابن السني في عمل اليوم والليلة برقم 54 وابن ماجه برقم 925",),
    "istighfar": ("البخاري مع الفتح 11/ 101، ومسلم 4/ 2075",),
    "kalimat": ("أحمد 2/ 290 والنسائي في عمل اليوم والليلة برقم 590 وابن السني برقم 68",),
    "salawat": ("الطبراني",),
}


def daily(slug: str, *second: int) -> Entry:
    return Entry(slug, CITATIONS[slug], second)


CHAPTERS = (
    Chapter(
        "morning",
        "أَذْكَارُ الصَّبَاحِ",
        "أذكار الصباح",
        (
            daily("opening", 1),
            daily("kursi", 2),
            daily("surahs", 4, 5, 6),
            daily("mulk", 7),
            daily("bika", 9),
            daily("sayyid-istighfar", 11),
            daily("ushhiduka", 12),
            daily("nimah", 14),
            daily("afini", 16),
            daily("hasbi", 17),
            daily("afiyah", 18),
            daily("alim-ghayb", 19),
            daily("bismillah", 20),
            daily("raditu", 21),
            daily("ya-hayy", 22),
            daily("fath", 23),
            daily("fitrah", 25),
            daily("subhanallah-bihamdih", 34),
            daily("tahlil-10", 28),
            daily("tahlil-100", 32),
            daily("adada-khalqih", 31),
            daily("ilm-nafi", 27),
            daily("istighfar", 33),
            daily("salawat", 29),
        ),
    ),
    Chapter(
        "evening",
        "أَذْكَارُ المَسَاءِ",
        "أذكار المساء",
        (
            daily("opening", 1),
            daily("kursi", 2),
            daily("surahs", 4, 5, 6),
            daily("mulk", 8),
            daily("bika", 10),
            daily("sayyid-istighfar", 11),
            daily("ushhiduka", 13),
            daily("nimah", 15),
            daily("afini", 16),
            daily("hasbi", 17),
            daily("afiyah", 18),
            daily("alim-ghayb", 19),
            daily("bismillah", 20),
            daily("raditu", 21),
            daily("ya-hayy", 22),
            daily("fath", 24),
            daily("fitrah", 26),
            daily("subhanallah-bihamdih", 34),
            daily("tahlil-10", 28),
            daily("istighfar", 33),
            daily("kalimat", 30),
            daily("salawat", 29),
        ),
    ),
    Chapter(
        "afterPrayer",
        "الأَذْكَارُ بَعْدَ السَّلَامِ مِنَ الصَّلَاةِ",
        "أذكار بعد الصلاة",
        (
            Entry("istighfar-salam", ("مسلم 1/ 414",), (None, None)),
            Entry("la-mani", ("البخاري 1/ 255 ومسلم 1/ 414",)),
            Entry("mukhlisin", ("مسلم 1/ 415",)),
            Entry("tasbih", ("مسلم 1/ 418",), (None, None, None, 28)),
            Entry("surahs", ("أبو داود 2/ 86 والنسائي 3/ 68",), (4, 5, 6)),
            Entry("kursi", ("النسائي في عمل اليوم والليلة برقم 100، وابن السني برقم 121",), (2,)),
            Entry("tahlil-yuhyi", ("التّرمذي 5/ 515 وأحمد 4/ 227",)),
            Entry("ilm-nafi", ("ابن ماجه",), (27,)),
        ),
    ),
)

SURAH_ENTRIES = {("morning", 3), ("evening", 3), ("afterPrayer", 5)}
KURSI_ENTRIES = {("morning", 2), ("evening", 2), ("afterPrayer", 6)}
SURAH_SLUGS = ((112, "ikhlas"), (113, "falaq"), (114, "nas"))
ONLY_AFTER = {
    ("afterPrayer", 7): ("بَعْدَ صَلَاةِ المَغْرِبِ وَالصُّبْحِ", ("fajr", "maghrib"), "الفجر والمغرب"),
    ("afterPrayer", 8): ("بَعْدَ السَّلَامِ مِنْ صَلَاةِ الفَجْرِ", ("fajr",), "الفجر"),
}
CORRECTIONS = {("afterPrayer", 4): ("سُبْحَانَ اللَّهُ", "سُبْحَانَ اللَّهِ")}

REMINDERS = (
    "afterPrayer-4-subhanallah",
    "afterPrayer-4-hamd",
    "afterPrayer-4-takbir",
    "afterPrayer-1-istighfar",
    "morning-18-subhanallah-bihamdih",
    "morning-21-adada-khalqih",
    "morning-19-tahlil-10",
    "morning-23-istighfar",
    "morning-24-salawat",
    "morning-10-hasbi",
    "morning-14-raditu",
    "morning-15-ya-hayy",
)
TASBEEH = ("سبحان الله", "الحمد لله", "الله أكبر", "أستغفر الله")

UNCHECKED = (
    "afterPrayer-1-istighfar", "afterPrayer-1-salam", "afterPrayer-2-la-mani", "afterPrayer-3-mukhlisin",
    "afterPrayer-4-subhanallah", "afterPrayer-4-hamd", "afterPrayer-4-takbir", "afterPrayer-7-tahlil-yuhyi",
)

DECISIONS = (
    Point(
        "أول خطوة تبدو من كلام المؤلف، والمصدر تحتها يوهم أنها حديث",
        ("morning-1-opening", "evening-1-opening"),
        "تظهر أول خطوة في الصباح والمساء، وتحتها «أبو داود برقم 3667».",
        "الحديث الذي يذكره الكتاب هنا عن فضل الجلوس مع الذاكرين، وليس فيه هذه الكلمات."
        " تبدو الجملة افتتاحًا من المؤلف للباب.",
        "حذف الخطوة من المجموعتين، فيصبح الصباح 25 خطوة والمساء 23.",
        (("morning-1-opening", "لأن أقعد مع قوم يذكرون الله"),),
    ),
    Point(
        "حركتان تبدوان خطأ في [[evening-4-mulk]]",
        ("evening-4-mulk",),
        "مكتوب «وَشَرَّ مَا بَعْدَهَا» بفتح الراء، و«رَبَّ أَعُوذُ بِكَ مِنْ عَذَابٍ» بفتح الباء.",
        "[[morning-4-mulk]] في نسخة الكتاب نفسها تكتبهما بالكسر: «وَشَرِّ» و«رَبِّ»."
        " والنسخة الثانية تكسر «رَبِّ» أيضًا وتترك «وشر» بلا حركات.",
        "تصحيحهما إلى «وَشَرِّ مَا بَعْدَهَا» و«رَبِّ أَعُوذُ بِكَ».",
        (
            ("evening-4-mulk", "وَشَرَّ مَا بَعْدَهَا"), ("evening-4-mulk", "رَبَّ أَعُوذُ بِكَ مِنْ عَذَابٍ"),
            ("morning-4-mulk", "وَشَرِّ مَا بَعْدَهُ"), ("morning-4-mulk", "رَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ"),
            ("second-8", "وشر ما بعدها"), ("second-8", "رَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ"),
        ),
        marked=(("evening-4-mulk", "وَشَرَّ"), ("evening-4-mulk", "رَبَّ")),
    ),
    Point(
        "حركات ناقصة في أربع كلمات",
        (
            "morning-6-sayyid-istighfar", "evening-6-sayyid-istighfar", "morning-9-afini", "evening-9-afini",
            "morning-13-bismillah", "evening-13-bismillah", "afterPrayer-8-ilm-nafi",
        ),
        "مكتوب «وَأَنَا عَبْدُك» و«لَا إِلَه إِلَّا أَنْتَ» (المرة الأولى في الخطوة، والثانية سليمة)"
        " و«بِسْمِ اللَّهِ الذِي» و«وعَمَلًا».",
        "النسخة الثانية تكتبها كاملة: «عَبْدُكَ» و«إِلَهَ» و«الَّذِي» و«وَعَمَلاً». الحروف نفسها لا تختلف.",
        "إكمال الحركات كما في النسخة الثانية.",
        (
            ("morning-6-sayyid-istighfar", "عَبْدُك،"), ("evening-6-sayyid-istighfar", "عَبْدُك،"),
            ("morning-9-afini", "إِلَه إِلَّا"), ("evening-9-afini", "إِلَه إِلَّا"),
            ("morning-13-bismillah", "الذِي"), ("evening-13-bismillah", "الذِي"),
            ("afterPrayer-8-ilm-nafi", "وعَمَلًا"),
            ("second-11", "عَبْدُكَ"), ("second-16", "إِلَهَ"), ("second-20", "الَّذِي"), ("second-27", "وَعَمَلاً"),
        ),
    ),
    Point(
        "ثماني خطوات بعد الصلاة لم تُقارن بنسخة أخرى",
        UNCHECKED,
        "[[afterPrayer-2-la-mani]] و[[afterPrayer-3-mukhlisin]] كما في نسخة الكتاب. والباقي تغيّر هكذا:"
        " [[afterPrayer-1-istighfar]] و[[afterPrayer-1-salam]] كانتا ذكرًا واحدًا، وكلمة «ثلاثًا» صارت العدد 3."
        " [[afterPrayer-4-subhanallah]] و[[afterPrayer-4-hamd]] و[[afterPrayer-4-takbir]] كانت جملة واحدة:"
        " صُححت «سُبْحَانَ اللَّهُ» إلى «سُبْحَانَ اللَّهِ»، وحُذفت الواو من أول الاثنتين الأخريين،"
        " وصارت «ثلاثًا وثلاثين مرة» العدد 33."
        " و[[afterPrayer-7-tahlil-yuhyi]] خرج منها «بعد صلاة المغرب والصبح» وصار شرطًا لظهورها.",
        "النسخة الثانية فيها الصباح والمساء فقط. راجعتُ تشكيل هذه الخطوات ولم أجد حرفًا ناقص الحركة، لكن هذا لا يغني عن الكتاب."
        " وأذكر، من غير تحقق، أن بعض الطبعات تزيد «ثلاثًا» بعد «قَدِيرٌ» في [[afterPrayer-2-la-mani]].",
        "قارن الخطوات الثماني بالكتاب المطبوع كلمة كلمة، واذكر أي اختلاف.",
        question="هل كلمة «ثلاثًا» مطبوعة بعد «قَدِيرٌ» في [[afterPrayer-2-la-mani]]؟",
        answer="نعم في الطبعات الأحدث: «[ثلاثاً]» بين معقوفين في طبعتي 1435هـ و1436هـ والطبعة 42،"
        " والهامش يقول إنها زيادة من البخاري برقم 6473. وليست في طبعتي 1421هـ و1427هـ. أُضيفت كما طُبعت."
        " وقورنت الخطوات الثماني بصور الطبعة 42: الكلمات والأعداد مطابقة،"
        " وضُبط سكون «الْ» وعلامات الترقيم على المطبوع.",
    ),
    Point(
        "رقم صفحة أبي داود في «رضيت بالله ربًّا»",
        ("morning-14-raditu", "evening-14-raditu"),
        "المصدر «أبو داود 4/ 418».",
        "النسخة الثانية تكتب 4/ 318. وكل صفحات سنن أبي داود الأخرى في هذا الباب بين 4/ 317 و4/ 324.",
        "إن كان في كتابك 4/ 318 نصححه، وإن كان 4/ 418 يبقى كما هو.",
        (
            ("morning-14-raditu", "وأبو داود 4/ 418"), ("evening-14-raditu", "وأبو داود 4/ 418"),
            ("second-21", "وأبو داود، 4/ 318"),
        ),
        question="هل رقم أبي داود في كتابك 4/ 318 أم 4/ 418؟",
        answer="4/ 318 في الطبعات الخمس التي فُتحت صورها. صُحح في الصباح والمساء.",
    ),
    Point(
        "كلمة ساقطة من مصدر «حسبي الله»",
        ("morning-10-hasbi", "evening-10-hasbi"),
        "المصدر في التطبيق «ابن السني برقم 71» وحده.",
        "تكملته في نسخة الكتاب «وأبو موقوف 4/ 321»، وهي ناقصة، فلم أضعها."
        " النسخة الثانية تكتب «وأبو داود موقوفاً، 4/ 321».",
        "كتابة «ابن السني برقم 71 وأبو داود 4/ 321».",
        (
            ("morning-10-hasbi", "وأبو موقوف 4/ 321"), ("evening-10-hasbi", "وأبو موقوف 4/ 321"),
            ("second-17", "وأبو داود موقوفاً، 4/ 321"),
        ),
    ),
    Point(
        "«لا إله إلا الله وحده لا شريك له»: 10 مرات أم مرة؟ وأي مصدر؟",
        ("morning-19-tahlil-10", "evening-19-tahlil-10", "morning-20-tahlil-100"),
        "العدد 10 في الصباح والمساء، والمصدر «النسائي في عمل اليوم والليلة برقم 24» وحده."
        " وفي الصباح تأتي بعدها خطوة بالنص نفسه وعددها 100.",
        "الكتاب يقول: عشر مرات، أو مرة واحدة عند الكسل. ويذكر المئة ذكرًا مستقلًا في الصباح."
        " والنسخة الثانية تضيف للعشر مصدرين ليسا في نسخة الكتاب: صحيح البخاري 6404 وصحيح مسلم 2693.",
        "إبقاء 10 ثم 100 كما رتبها الكتاب، وإبقاء مصدر الكتاب.",
        (
            ("morning-19-tahlil-10", "أو مرة واحدة عند الكسل"),
            ("second-28", "صحيح البخاري: 6404"), ("second-28", "صحيح مسلم: 2693"),
        ),
        later="العدد باقٍ. وأُضيف للعشر «أحمد برقم 8719» قبل النسائي، كما في الطبعة 42، ص 66.",
    ),
    Point(
        "«أستغفر الله وأتوب إليه» 100 مرة في المساء أيضًا؟",
        ("evening-20-istighfar", "morning-23-istighfar"),
        "العدد 100 في الصباح و100 في المساء، كما في نسخة الكتاب.",
        "النسخة الثانية تقول «مِائَةُ مَرَّةٍ فِي اليَومِ» وتضعها في الصباح فقط.",
        "إن كانت «في اليوم» مطبوعة تُحذف الخطوة من المساء، وإلا تبقى.",
        (("second-33", "مِائَةُ مَرَّةٍ فِي اليَومِ"),),
        question="هل في كتابك كلمة «في اليوم» بعد «مائة مرة»؟",
        answer="نعم، «مِائَةَ مَرَّةٍ فِي الْيَوْمِ» في الطبعات الخمس، من غير تحديد صباح أو مساء."
        " حُذفت الخطوة من المساء وبقيت في الصباح، فيكون العدد 100 في اليوم. واختيار الصباح منا، لا من الكتاب.",
    ),
    Point(
        "حديث الصلاة على النبي عشرًا مختلف في صحته",
        ("morning-24-salawat", "evening-22-salawat"),
        "العدد 10 والمصدر «الطبراني»، كما في الكتاب.",
        "الكتاب يقول إن أحد إسناديه جيد. والنسخة الثانية تضيف أنه مذكور أيضًا في «ضعيف الترغيب والترهيب» برقم 396"
        " و«السلسلة الضعيفة» برقم 5788.",
        "إبقاؤه كما اختاره المؤلف.",
        (
            ("morning-24-salawat", "بإسنادين أحدهما جيد"),
            ("second-29", "وضعيف الترغيب والترهيب برقم: 396"), ("second-29", "السلسلة الضعيفة برقم: 5788"),
        ),
    ),
)

CHOICES = (
    Point(
        "«وَشِرْكِهِ» أم «وَشَرَكِهِ»، و«شَأْنِي» أم «شَأْنِيَ»",
        ("morning-12-alim-ghayb", "evening-12-alim-ghayb", "morning-15-ya-hayy", "evening-15-ya-hayy"),
        "«وَشِرْكِهِ» بكسر الشين، و«شَأْنِي» بلا فتحة على الياء، كما في نسخة الكتاب.",
        "النسخة الثانية تكتب «وَشَرَكِهِ» بفتحتين و«شَأْنِيَ» بفتح الياء."
        " «الشِّرك» معروف، و«الشَّرَك» هو المصيدة. وفي حد علمي اللفظان مرويان، والياء تصح ساكنة ومفتوحة.",
        "إبقاء لفظ الكتاب في الكلمتين.",
        (
            ("morning-12-alim-ghayb", "وَشِرْكِهِ"), ("evening-12-alim-ghayb", "وَشِرْكِهِ"),
            ("morning-15-ya-hayy", "شَأْنِي كُلَّهُ"), ("evening-15-ya-hayy", "شَأْنِي كُلَّهُ"),
            ("second-19", "وَشَرَكِهِ"), ("second-22", "شَأْنِيَ"),
        ),
        later="«شَأْنِي» صارت «شَأْنِيَ» كما في الطبعة 42، ص 64، وطبعتي 1435هـ وشوال 1436هـ."
        " وهي «شَأْنِي» في طبعتي 1421هـ و1427هـ. و«وَشِرْكِهِ» باقية، وهي كذلك في الطبعة 42، ص 63.",
    ),
    Point(
        "الاستعاذة قبل آية الكرسي",
        ("morning-2-kursi", "evening-2-kursi", "afterPrayer-6-kursi"),
        "الاستعاذة باقية في سطر وحدها قبل الآية، في المواضع الثلاثة.",
        "الكتاب يكتبها قبل الآية، وهي ليست من نص تنزيل.",
        "إبقاؤها.",
        (("morning-2-kursi", "أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ"),),
    ),
    Point(
        "واو العطف في تسبيحات ما بعد الصلاة",
        ("afterPrayer-4-hamd", "afterPrayer-4-takbir"),
        "الخطوتان «الحَمْدُ لِلَّهِ» و«اللَّهُ أَكْبَرُ» بلا واو.",
        "الكتاب يكتبها جملة واحدة: «سبحان الله، والحمد لله، والله أكبر». بعد التقسيم تبدأ كل خطوة وحدها.",
        "إبقاؤهما بلا واو.",
    ),
    Point(
        "المصدر بلا حكم على الحديث",
        (),
        "تحت كل ذكر أسماء الكتب وأرقامها كما كتبها الكتاب. وفي الإنجليزية أسماء الكتب فقط.",
        "الفضل («من قالها…») والحكم على الحديث («حسّنه» و«صححه») و«انظر…» موجودة في هذه الصفحة فقط."
        " والتصميم الذي وافقتَ عليه يعرض الأسماء بلا أرقام.",
        "إبقاء الأرقام في العربية.",
    ),
    Point(
        "عبارات التذكير",
        (),
        f"{len(REMINDERS)} عبارة قصيرة من الخطوات نفسها، مذكورة في آخر الصفحة.",
        "تركتُ خطوات قصيرة أخرى لأنها مرتبطة بوقت أو بالصلاة: «اللهم بك أصبحنا» و«اللهم بك أمسينا»"
        " و«بسم الله الذي لا يضر» و«أعوذ بكلمات الله التامات» و«اللهم إني أسألك علمًا نافعًا» و«اللهم أنت السلام»."
        " وتركتُ أيضًا جملة النقطة 1.",
        "الموافقة على القائمة، أو ذكر ما يُحذف منها.",
    ),
    Point(
        "إملاء ستة أسماء سور",
        (),
        "الأسماء كما في ملف تنزيل: «ابراهيم» و«سبإ» و«الانسان» و«النبإ» و«الإنفطار» و«الإنشقاق».",
        "المعتاد: «إبراهيم» و«سبأ» و«الإنسان» و«النبأ» و«الانفطار» و«الانشقاق»."
        " هذه أسماء للعرض وليست من نص القرآن.",
        "كتابتها بالإملاء المعتاد.",
    ),
    Point(
        "آخر آيتين من سورة البقرة ليستا في أذكار المساء",
        (),
        "الآيتان 285 و286 غير موجودتين في التطبيق.",
        "النسخة الثانية تضعهما في أذكار المساء مرة واحدة، ومصدرهما عندها البخاري 4008 ومسلم 807."
        " وليستا في هذا الباب من نسخة الكتاب.",
        "عدم إضافتهما، لأن التطبيق يتبع الكتاب.",
        (("second-3", "أخرجه البخاري (4008)، ومسلم (807)"), ("second-3", "[البقرة 285 - 286]")),
    ),
)

REMOVED = ("morning-1-opening", "evening-1-opening", "evening-20-istighfar")
VOWELS = {
    "evening-4-mulk": (
        ("وَشَرَّ مَا بَعْدَهَا", "وَشَرِّ مَا بَعْدَهَا"),
        ("رَبَّ أَعُوذُ بِكَ مِنْ عَذَابٍ", "رَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ"),
    ),
    "morning-6-sayyid-istighfar": (("عَبْدُك،", "عَبْدُكَ،"),),
    "evening-6-sayyid-istighfar": (("عَبْدُك،", "عَبْدُكَ،"),),
    "morning-9-afini": (("إِلَه إِلَّا", "إِلَهَ إِلَّا"),),
    "evening-9-afini": (("إِلَه إِلَّا", "إِلَهَ إِلَّا"),),
    "morning-13-bismillah": (("الذِي", "الَّذِي"),),
    "evening-13-bismillah": (("الذِي", "الَّذِي"),),
    "afterPrayer-8-ilm-nafi": (("وعَمَلًا", "وَعَمَلًا"),),
    "morning-15-ya-hayy": (("شَأْنِي كُلَّهُ", "شَأْنِيَ كُلَّهُ"),),
    "evening-15-ya-hayy": (("شَأْنِي كُلَّهُ", "شَأْنِيَ كُلَّهُ"),),
}
SOURCES = {
    **dict.fromkeys(("morning-10-hasbi", "evening-10-hasbi"), "ابن السني برقم 71 وأبو داود 4/ 321"),
    **dict.fromkeys(
        ("morning-14-raditu", "evening-14-raditu"),
        "أحمد 4/ 337 والنسائي في عمل اليوم والليلة برقم 4 وابن السني برقم 68 وأبو داود 4/ 318 والتّرمذي 5/ 465",
    ),
    **dict.fromkeys(("morning-5-bika", "evening-5-bika"), "البخاري في الأدب المفرد برقم 1199 والتّرمذي 5/ 466"),
    **dict.fromkeys(
        ("morning-19-tahlil-10", "evening-19-tahlil-10"),
        "أحمد برقم 8719 والنسائي في عمل اليوم والليلة برقم 24",
    ),
    **dict.fromkeys(
        ("morning-9-afini", "evening-9-afini"),
        "أبو داود 4/ 324، وأحمد 5/ 42 والنسائي في عمل اليوم والليلة برقم 22"
        " وابن السني برقم 69 والبخاري في الأدب المفرد برقم 701",
    ),
    **dict.fromkeys(("morning-11-afiyah", "evening-11-afiyah"), "أبو داود برقم 5074 وابن ماجه برقم 3871"),
    **dict.fromkeys(("morning-12-alim-ghayb", "evening-12-alim-ghayb"), "التّرمذي برقم 3392 وأبو داود برقم 5067"),
    **dict.fromkeys(
        ("morning-13-bismillah", "evening-13-bismillah"),
        "أبو داود 4/ 323 والتّرمذي 5/ 465 وابن ماجه برقم 3869 وأحمد برقم 446",
    ),
}
SOURCE_PAGES = {
    "bika": "58", "afini": "61", "afiyah": "62", "alim-ghayb": "63", "bismillah": "63", "tahlil-10": "66",
}
PRINTED_REPEAT = " [ثلاثًا]"
PRINTED = {
    "afterPrayer-1-salam": (
        "اللَّهُمَّ أَنْتَ السَّلَامُ، وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ",
        "46 و47",
    ),
    "afterPrayer-2-la-mani": (
        "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ"
        " [ثلاثًا]، اللَّهُمَّ لَا مَانِعَ لِمَا أَعْطَيْتَ، وَلَا مُعْطِيَ لِمَا مَنَعْتَ، وَلَا يَنْفَعُ ذَا الْجَدِّ مِنْكَ الْجَدُّ",
        "47",
    ),
    "afterPrayer-3-mukhlisin": (
        "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ، وَلَهُ الْحَمْدُ، وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ."
        " لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ، لَا إِلَهَ إِلَّا اللَّهُ، وَلَا نَعْبُدُ إِلَّا إِيَّاهُ،"
        " لَهُ النِّعْمَةُ وَلَهُ الْفَضْلُ وَلَهُ الثَّنَاءُ الْحَسَنُ،"
        " لَا إِلَهَ إِلَّا اللَّهُ مُخْلِصِينَ لَهُ الدِّينَ وَلَوْ كَرِهَ الْكَافِرُونَ",
        "47 و48",
    ),
    "afterPrayer-4-hamd": ("الْحَمْدُ لِلَّهِ", "48"),
    "afterPrayer-4-tahlil": (
        "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ",
        "48",
    ),
    "afterPrayer-7-tahlil-yuhyi": (
        "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ يُحْيِي وَيُمِيتُ"
        " وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ",
        "51",
    ),
    "morning-4-mulk": (
        "أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا"
        " اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ"
        " شَيْءٍ قَدِيرٌ، رَبِّ أَسْأَلُكَ خَيْرَ مَا فِي هَذَا الْيَوْمِ وَخَيْرَ مَا بَعْدَهُ،"
        " وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِي هَذَا الْيَوْمِ وَشَرِّ مَا بَعْدَهُ، رَبِّ أَعُوذُ"
        " بِكَ مِنَ الْكَسَلِ وَسُوءِ الْكِبَرِ، رَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ فِي النَّارِ"
        " وَعَذَابٍ فِي الْقَبْرِ",
        "57 و58",
    ),
    "morning-5-bika": (
        "اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ"
        " وَإِلَيْكَ النُّشُورُ",
        "58",
    ),
    **dict.fromkeys(
        ("morning-6-sayyid-istighfar", "evening-6-sayyid-istighfar"),
        (
            "اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ،"
            " وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا"
            " صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي"
            " فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ",
            "58 و59",
        ),
    ),
    "morning-7-ushhiduka": (
        "اللَّهُمَّ إِنِّي أَصْبَحْتُ أُشْهِدُكَ، وَأُشْهِدُ حَمَلَةَ عَرْشِكَ، وَمَلَائِكَتَكَ،"
        " وَجَمِيعَ خَلْقِكَ، أَنَّكَ أَنْتَ اللَّهُ لَا إِلَهَ إِلَّا أَنْتَ وَحْدَكَ لَا"
        " شَرِيكَ لَكَ، وَأَنَّ مُحَمَّدًا عَبْدُكَ وَرَسُولُكَ",
        "59",
    ),
    "morning-8-nimah": (
        "اللَّهُمَّ مَا أَصْبَحَ بِي مِنْ نِعْمَةٍ أَوْ بِأَحَدٍ مِنْ خَلْقِكَ فَمِنْكَ وَحْدَكَ"
        " لَا شَرِيكَ لَكَ، فَلَكَ الْحَمْدُ وَلَكَ الشُّكْرُ",
        "60",
    ),
    **dict.fromkeys(
        ("morning-9-afini", "evening-9-afini"),
        (
            "اللَّهُمَّ عَافِنِي فِي بَدَنِي، اللَّهُمَّ عَافِنِي فِي سَمْعِي، اللَّهُمَّ عَافِنِي"
            " فِي بَصَرِي، لَا إِلَهَ إِلَّا أَنْتَ. اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْكُفْرِ،"
            " وَالْفَقْرِ، وَأَعُوذُ بِكَ مِنْ عَذَابِ الْقَبْرِ، لَا إِلَهَ إِلَّا أَنْتَ",
            "60 و61",
        ),
    ),
    **dict.fromkeys(
        ("morning-10-hasbi", "evening-10-hasbi"),
        (
            "حَسْبِيَ اللَّهُ لَا إِلَهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ"
            " الْعَظِيمِ",
            "61",
        ),
    ),
    **dict.fromkeys(
        ("morning-11-afiyah", "evening-11-afiyah"),
        (
            "اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِي الدُّنْيَا وَالْآخِرَةِ،"
            " اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ: فِي دِينِي وَدُنْيَايَ"
            " وَأَهْلِي، وَمَالِي، اللَّهُمَّ اسْتُرْ عَوْرَاتِي، وَآمِنْ رَوْعَاتِي، اللَّهُمَّ"
            " احْفَظْنِي مِنْ بَيْنِ يَدَيَّ، وَمِنْ خَلْفِي، وَعَنْ يَمِينِي، وَعَنْ شِمَالِي،"
            " وَمِنْ فَوْقِي، وَأَعُوذُ بِعَظَمَتِكَ أَنْ أُغْتَالَ مِنْ تَحْتِي",
            "61 و62",
        ),
    ),
    **dict.fromkeys(
        ("morning-12-alim-ghayb", "evening-12-alim-ghayb"),
        (
            "اللَّهُمَّ عَالِمَ الْغَيْبِ وَالشَّهَادَةِ فَاطِرَ السَّمَوَاتِ وَالْأَرْضِ، رَبَّ"
            " كُلِّ شَيْءٍ وَمَلِيكَهُ، أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا أَنْتَ، أَعُوذُ بِكَ مِنْ"
            " شَرِّ نَفْسِي، وَمِنْ شَرِّ الشَّيْطَانِ وَشِرْكِهِ، وَأَنْ أَقْتَرِفَ عَلَى نَفْسِي"
            " سُوءًا، أَوْ أَجُرَّهُ إِلَى مُسْلِمٍ",
            "62 و63",
        ),
    ),
    **dict.fromkeys(
        ("morning-13-bismillah", "evening-13-bismillah"),
        (
            "بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي"
            " السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ",
            "63",
        ),
    ),
    **dict.fromkeys(
        ("morning-14-raditu", "evening-14-raditu"),
        (
            "رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ صَلَّى اللَّهُ"
            " عَلَيْهِ وَسَلَّمَ نَبِيًّا",
            "63",
        ),
    ),
    "morning-16-fath": (
        "أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ رَبِّ الْعَالَمِينَ، اللَّهُمَّ إِنِّي"
        " أَسْأَلُكَ خَيْرَ هَذَا الْيَوْمِ: فَتْحَهُ، وَنَصْرَهُ، وَنُورَهُ، وَبَرَكَتَهُ،"
        " وَهُدَاهُ، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِيهِ وَشَرِّ مَا بَعْدَهُ",
        "64 و65",
    ),
    "morning-17-fitrah": (
        "أَصْبَحْنَا عَلَى فِطْرَةِ الْإِسْلَامِ، وَعَلَى كَلِمَةِ الْإِخْلَاصِ، وَعَلَى دِينِ"
        " نَبِيِّنَا مُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ، وَعَلَى مِلَّةِ أَبِينَا"
        " إِبْرَاهِيمَ، حَنِيفًا مُسْلِمًا وَمَا كَانَ مِنَ الْمُشْرِكِينَ",
        "65",
    ),
    **dict.fromkeys(
        ("morning-19-tahlil-10", "evening-19-tahlil-10"),
        (
            "لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ،"
            " وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ",
            "66",
        ),
    ),
    "morning-20-tahlil-100": (
        "لَا إِلَهَ إِلَّا اللَّهُ، وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ"
        " وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ",
        "66",
    ),
    "morning-21-adada-khalqih": (
        "سُبْحَانَ اللَّهِ وَبِحَمْدِهِ: عَدَدَ خَلْقِهِ، وَرِضَا نَفْسِهِ، وَزِنَةَ عَرْشِهِ،"
        " وَمِدَادَ كَلِمَاتِهِ",
        "67",
    ),
    "evening-4-mulk": (
        "أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ"
        " وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ"
        " قَدِيرٌ، رَبِّ أَسْأَلُكَ خَيْرَ مَا فِي هَذِهِ اللَّيْلَةِ وَخَيْرَ مَا بَعْدَهَا،"
        " وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِي هَذِهِ اللَّيْلَةِ وَشَرِّ مَا بَعْدَهَا، رَبِّ"
        " أَعُوذُ بِكَ مِنَ الْكَسَلِ وَسُوءِ الْكِبَرِ، رَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ فِي"
        " النَّارِ وَعَذَابٍ فِي الْقَبْرِ",
        "57 و58",
    ),
    "evening-5-bika": (
        "اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ"
        " وَإِلَيْكَ الْمَصِيرُ",
        "58",
    ),
    "evening-7-ushhiduka": (
        "اللَّهُمَّ إِنِّي أَمْسَيْتُ أُشْهِدُكَ، وَأُشْهِدُ حَمَلَةَ عَرْشِكَ، وَمَلَائِكَتَكَ،"
        " وَجَمِيعَ خَلْقِكَ، أَنَّكَ أَنْتَ اللَّهُ لَا إِلَهَ إِلَّا أَنْتَ وَحْدَكَ لَا"
        " شَرِيكَ لَكَ، وَأَنَّ مُحَمَّدًا عَبْدُكَ وَرَسُولُكَ",
        "59",
    ),
    "evening-8-nimah": (
        "اللَّهُمَّ مَا أَمْسَى بِي مِنْ نِعْمَةٍ أَوْ بِأَحَدٍ مِنْ خَلْقِكَ فَمِنْكَ وَحْدَكَ"
        " لَا شَرِيكَ لَكَ، فَلَكَ الْحَمْدُ وَلَكَ الشُّكْرُ",
        "60",
    ),
    "evening-16-fath": (
        "أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ رَبِّ الْعَالَمِينَ، اللَّهُمَّ إِنِّي"
        " أَسْأَلُكَ خَيْرَ هَذِهِ اللَّيْلَةِ: فَتْحَهَا، وَنَصْرَهَا، وَنُورَهَا،"
        " وَبَرَكَتَهَا، وَهُدَاهَا، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِيهَا وَشَرِّ مَا بَعْدَهَا",
        "64 و65",
    ),
    "evening-17-fitrah": (
        "أَمْسَيْنَا عَلَى فِطْرَةِ الْإِسْلَامِ، وَعَلَى كَلِمَةِ الْإِخْلَاصِ، وَعَلَى دِينِ"
        " نَبِيِّنَا مُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ، وَعَلَى مِلَّةِ أَبِينَا"
        " إِبْرَاهِيمَ، حَنِيفًا مُسْلِمًا وَمَا كَانَ مِنَ الْمُشْرِكِينَ",
        "65",
    ),
}
PRINTED_EDITIONS = (
    ("1421هـ، وزارة الشؤون الإسلامية", "https://islamcontent.com/storage/contents/9295/ar_Hisn_Almuslim1421.pdf"),
    ("الطبعة 34، رجب 1427هـ", "https://d1.islamhouse.com/data/ar/ih_books/single_01/ar_Hisn_Almuslim.pdf"),
    ("1435هـ، وزارة الشؤون الإسلامية", "https://d1.islamhouse.com/data/ar/ih_books/single/ar-hisn-998.pdf"),
    ("الطبعة 42، رمضان 1436هـ، وعليها ضُبط النص", "https://archive.org/details/7sn-muslem"),
    ("شوال 1436هـ", "https://d1.islamhouse.com/data/ar/ih_books/single_01/ar_Hisn_Almuslim1436.pdf"),
)

PRINTED_APPROVAL_DATE = "29 ديسمبر 2026"
PRINTED_APPROVALS = (
    "«شَأْنِي» صارت «شَأْنِيَ» في [[morning-15-ya-hayy]] و[[evening-15-ya-hayy]]: ص 64.",
    "السكون وعلامات الترقيم في 30 خطوة، 16 في الصباح و14 في المساء: ص 57 إلى 67، ورقم الصفحة تحت كل خطوة."
    " لم تتغير كلمة ولا حركة.",
    "مصدران أُضيفا: «البخاري في الأدب المفرد برقم 1199» في [[morning-5-bika]] و[[evening-5-bika]]: ص 58،"
    " و«أحمد برقم 8719» في [[morning-19-tahlil-10]] و[[evening-19-tahlil-10]]: ص 66.",
    "أرقام أحاديث أُضيفت: 701 في [[morning-9-afini]] و[[evening-9-afini]]: ص 61،"
    " و5074 و3871 في [[morning-11-afiyah]] و[[evening-11-afiyah]]: ص 62،"
    " و3392 و5067 في [[morning-12-alim-ghayb]] و[[evening-12-alim-ghayb]]: ص 63،"
    " و3869 و446 في [[morning-13-bismillah]] و[[evening-13-bismillah]]: ص 63.",
)
PRINTED_LIMITS = (
    "سكون «الْ» ناقص في الطبعة 42 في «وَالْفَقْرِ» ص 60، و«الْقَبْرِ» و«وَالْآخِرَةِ» ص 61،"
    " و«الْغَيْبِ» ص 62، و«الْيَوْمِ» ص 64. كُتب كاملًا.",
    "وعلامات أخرى ناقصة فيها وبقيت كاملة في التطبيق: «وَخَيْرَ» الثانية ص 57، و«الذُّنُوبَ» ص 59،"
    " و«عَلَيْهِ تَوَكَّلْتُ» ص 61، و«بَيْنِ» ص 62، و«الشَّيْطَانِ» و«السَّمَاءِ» ص 63،"
    " و«أَسْتَغِيثُ» و«وَنُورَهُ» ص 64، و«أَصْبَحْنَا» و«الْمُشْرِكِينَ» ص 65."
    " و«عَلَى» في [[morning-19-tahlil-10]] و[[evening-19-tahlil-10]] مطبوعة ص 66 بألف صغيرة لا يكتبها التطبيق.",
    "«نَبِيِّنَا» في [[morning-24-salawat]] و[[evening-22-salawat]] مطبوعة ص 68 بفتح الباء، ويبدو خطأ طباعة."
    " الطبعة نفسها تكسرها ص 65، فبقيت بالكسر.",
    "لفظ المساء مطبوع في الهامش بلا تشكيل. فكلماته المختلفة عن الصباح بتشكيل نسخة الكتاب الرقمية، وترقيمه كترقيم الصباح.",
)

NOTES = {
    step_id: "هذا آخر الآية 129 من سورة التوبة. بقي بإملاء الكتاب، ولم يُؤخذ من ملف تنزيل."
    for step_id in ("morning-10-hasbi", "evening-10-hasbi")
}

CHANGES = (
    "حُذفت جملة الافتتاح «الحمد لله وحده…» من أول الصباح والمساء (النقطة 1).",
    "تصحيحات الحركات: «سُبْحَانَ اللَّهُ» صارت «سُبْحَانَ اللَّهِ» في [[afterPrayer-4-subhanallah]] (النقطة 4)،"
    " و«وَشَرَّ» و«رَبَّ» صارتا «وَشَرِّ» و«رَبِّ» في [[evening-4-mulk]] (النقطة 2)،"
    " واكتملت حركات «عَبْدُكَ» و«إِلَهَ» و«الَّذِي» و«وَعَمَلًا» (النقطة 3).",
    "تقسيم: السور الثلاث في المجموعات الثلاث، والاستغفار مع «اللهم أنت السلام» في [[afterPrayer-1-istighfar]]"
    " و[[afterPrayer-1-salam]]، والتسبيح من [[afterPrayer-4-subhanallah]] إلى [[afterPrayer-4-tahlil]]."
    " كل جزء صار خطوة لها عددها.",
    "واو العطف حُذفت من أول [[afterPrayer-4-hamd]] و[[afterPrayer-4-takbir]].",
    "ما بين الأقواس صار عددًا («ثلاثًا» و«ثلاثًا وثلاثين مرة» و«مرة واحدة»)"
    " أو شرطًا للظهور («بعد صلاة المغرب والصبح» و«بعد السلام من صلاة الفجر»).",
    "القرآن: آية الكرسي والسور الثلاث من ملف تنزيل كما هي، والبسملة مع الآية الأولى كما في الملف.",
    "المصدر: بقيت أسماء الكتب وأرقامها، وبقي الفضل والحكم على الحديث و«انظر…» في هذه الصفحة فقط.",
    "«وأبو موقوف 4/ 321» في مصدر [[morning-10-hasbi]] و[[evening-10-hasbi]] صارت «وأبو داود 4/ 321» (النقطة 6).",
    "«[ثلاثًا]» أُضيفت بعد «قَدِيرٌ» في [[afterPrayer-2-la-mani]] كما في الطبعات الأحدث (النقطة 4).",
    "سكون «الْ» وعلامات الترقيم ضُبطت على الطبعة 42 في [[afterPrayer-1-salam]] و[[afterPrayer-2-la-mani]]"
    " و[[afterPrayer-3-mukhlisin]] و[[afterPrayer-4-hamd]] و[[afterPrayer-4-tahlil]] و[[afterPrayer-7-tahlil-yuhyi]]"
    " (النقطة 4). وسكون «الْكَافِرُونَ» و«الْحَمْدُ» و«الْجَدُّ» ناقص في مواضع من الطبعة 42 وموجود في الأقدم، فكُتب.",
    "«أبو داود 4/ 418» صارت «أبو داود 4/ 318» في مصدر [[morning-14-raditu]] و[[evening-14-raditu]] (النقطة 5).",
    "«أستغفر الله وأتوب إليه» 100 مرة حُذفت من المساء وبقيت في [[morning-23-istighfar]] (النقطة 8).",
    "ضُبط الصباح والمساء على الطبعة 42: «شَأْنِيَ»، والسكون وعلامات الترقيم في 30 خطوة، ومصادر 12 خطوة."
    " التفصيل في قسم «الصباح والمساء والكتاب المطبوع».",
    "ستة أسماء سور كُتبت بالإملاء المعتاد بدل إملاء ملف تنزيل (النقطة 15).",
    "مسافة ناقصة في نسخة الكتاب بعد «موارد» أُضيفت في مصدر [[morning-8-nimah]] و[[evening-8-nimah]].",
)
UNUSED_ERRORS = (
    "مصدر [[morning-16-fath]] و[[evening-16-fath]] يشير إلى «زاد المعاد 2/ 273»، والنسخة الثانية تكتب 2/ 373.",
    "في كلام الكتاب عن [[afterPrayer-6-kursi]] مكتوب «وصححه الجامع»، ويبدو أن كلمات سقطت منه.",
)

SURAH_NAMES = {
    "ابراهيم": "إبراهيم",
    "سبإ": "سبأ",
    "الانسان": "الإنسان",
    "النبإ": "النبأ",
    "الإنفطار": "الانفطار",
    "الإنشقاق": "الانشقاق",
}

LETTER_NAMES = {
    "ء": "الهمزة", "آ": "الألف", "أ": "الألف", "ؤ": "الواو", "إ": "الألف", "ئ": "الياء", "ا": "الألف",
    "ب": "الباء", "ة": "التاء المربوطة", "ت": "التاء", "ث": "الثاء", "ج": "الجيم", "ح": "الحاء", "خ": "الخاء",
    "د": "الدال", "ذ": "الذال", "ر": "الراء", "ز": "الزاي", "س": "السين", "ش": "الشين", "ص": "الصاد",
    "ض": "الضاد", "ط": "الطاء", "ظ": "الظاء", "ع": "العين", "غ": "الغين", "ف": "الفاء", "ق": "القاف",
    "ك": "الكاف", "ل": "اللام", "م": "الميم", "ن": "النون", "ه": "الهاء", "و": "الواو", "ى": "الألف المقصورة",
    "ي": "الياء",
}
MARK_NAMES = {
    "\u0651": "شدة", "\u0652": "سكون", "\u064b": "تنوين فتح", "\u064c": "تنوين ضم", "\u064d": "تنوين كسر",
    "\u064e": "فتحة", "\u064f": "ضمة", "\u0650": "كسرة",
}
SHADDA = "\u0651"
SUKUN = "\u0652"
FATHA = "\u064e"
FATHATAN = "\u064b"
IGNORED_IN_COMPARISON = {"\u0640", "\u0670", "\u06e2", "\u06e5"}
WORD = re.compile(r"[^\s،.:؛()\[\]{}*﴿﴾\-\d]+")
EDITORIAL = re.compile(r"[(){}\[\]*\r]")
STEP_LINK = re.compile(r"\[\[([\w-]+)\]\]")
REFERENCE_ITEM = re.compile(
    "(?P<title>صحيح الترغيب والترهيب|ضعيف الترغيب والترهيب|السلسلة الضعيفة|صحيح الترمذي|صحيح ابن ماجه|صحيح أبو داود"
    "|صحيح الجامع|الأدب المفرد|عمل اليوم والليلة|تحفة الأخيار|زاد المعاد|الزوائد|الفتح)"
    "|(?P<name>البخاري|مسلم|أبو داود|الترمذي|النسائي|ابن ماجه|أحمد|ابن السني|ابن حبان|الحاكم|الطبراني)"
    r"|(?P<volume>\d+)\s*/\s*(?P<page>\d+)|(?P<number>\d+)"
)


def nfc(text: str) -> str:
    return unicodedata.normalize("NFC", text)


def read_pinned(path: Path, sha256: str) -> str:
    data = path.read_bytes()
    actual = hashlib.sha256(data).hexdigest()
    if actual != sha256:
        raise ContentError(f"{path}: SHA-256 is {actual}, expected {sha256}")
    return data.decode("utf-8")


def parse_quran(text: str) -> dict[tuple[int, int], str]:
    ayahs = {}
    for line in text.splitlines():
        if line and not line.startswith("#"):
            surah, ayah, words = line.split("|", 2)
            ayahs[int(surah), int(ayah)] = words
    return ayahs


def quran_notice(text: str) -> str:
    start = text.index("# PLEASE DO NOT REMOVE OR CHANGE THIS COPYRIGHT BLOCK")
    return text[start:].strip()


def parse_quran_data(source: str) -> tuple[list[dict[str, str]], list[int]]:
    def table(name: str) -> str:
        match = re.search(rf"QuranData\.{name} = \[(.*?)\n\];", source, re.DOTALL)
        if not match:
            raise ContentError(f"quran-data.js has no {name} table")
        return match.group(1)

    surahs = [
        {"ar": arabic, "en": english}
        for arabic, english in re.findall(
            r"^\s*\[\d+, \d+, \d+, \d+, '([^']+)', \"([^\"]+)\",", table("Sura"), re.MULTILINE
        )
    ]
    starts = [int(surah) for surah in re.findall(r"\[(\d+), \d+\]", table("Page"))]
    if len(surahs) != SURAH_COUNT:
        raise ContentError(f"quran-data.js has {len(surahs)} surahs")
    if len(starts) != QURAN_PAGE_COUNT + 1 or starts[-1] != SURAH_COUNT + 1:
        raise ContentError(f"quran-data.js has {len(starts)} page starts")
    return surahs, starts[:-1]


def surah_text(quran: dict[tuple[int, int], str], surah: int) -> str:
    ayahs = [text for (number, _), text in sorted(quran.items()) if number == surah]
    if not ayahs:
        raise ContentError(f"surah {surah} is missing from the Quran text")
    return "\n".join(ayahs)


def take_bracket(text: str, expected: str) -> tuple[str, str]:
    match = re.fullmatch(r"(.+?)\s*\(([^()]+)\)(.*)", text, re.DOTALL)
    if not match or nfc(match.group(2)) != nfc(expected):
        raise ContentError(f"expected the note ({expected}) in: {text}")
    return match.group(1), match.group(3)


def drop_final_bracket(text: str, expected: str) -> str:
    before, after = take_bracket(text, expected)
    if after:
        raise ContentError(f"unexpected text after the note ({expected}): {after}")
    return before


def drop_prefix(text: str, prefix: str) -> str:
    if not text.startswith(prefix):
        raise ContentError(f"expected «{text}» to start with «{prefix}»")
    return text.removeprefix(prefix)


def shadda_first(text: str) -> str:
    return re.sub(f"([\u064b-\u0650]){SHADDA}", rf"{SHADDA}\1", nfc(text))


def correct(text: str, wrong: str, right: str) -> str:
    if nfc(text) != nfc(wrong):
        raise ContentError(f"expected {wrong} to correct, found {text}")
    return shadda_first(right)


def revowel(text: str, wrong: str, right: str) -> str:
    old, new = shadda_first(wrong), shadda_first(right)
    if skeleton(old) != skeleton(new):
        raise ContentError(f"«{wrong}» and «{right}» differ in more than vowels")
    if text.count(old) != 1:
        raise ContentError(f"expected «{wrong}» once in: {text}")
    return text.replace(old, new)


def as_printed(text: str, printed: str) -> str:
    def without_sukun_and_punctuation(value: str) -> str:
        return re.sub(f"[{SUKUN}،.:]", "", shadda_first(value))

    if without_sukun_and_punctuation(text) != without_sukun_and_punctuation(printed.replace(PRINTED_REPEAT, "")):
        raise ContentError(f"the printed text differs in more than sukun and punctuation: {printed}")
    return shadda_first(printed)


def spelling_changes(book: str, tanzil: str) -> tuple[str, ...]:
    respelled = {("يؤوده", "يئوده")}
    different = {(skeleton(a), skeleton(b)) for a, b in compare(book, tanzil).letters} - respelled
    if different:
        raise ContentError(f"the book's passage is not the expected one: {different}")
    words = zip(WORD.findall(book), WORD.findall(tanzil), strict=True)
    pairs = dict.fromkeys((ours, theirs) for ours, theirs in words if nfc(ours) != nfc(theirs))
    if not pairs:
        return ()
    listed = "، ".join(f"«{theirs}» بدل «{ours}»" for ours, theirs in pairs)
    return (f"كلمات يكتبها تنزيل بحروف أو علامات غير نسخة الكتاب، والقراءة واحدة: {listed}.",)


def split_entry(
    set_id: str, number: int, slug: str, raw: str, count: int, quran: dict[tuple[int, int], str]
) -> list[Piece]:
    key = (set_id, number)
    if key in SURAH_ENTRIES:
        changes = ("قُسم الذكر إلى ثلاث خطوات.", "النص من ملف تنزيل كما هو، كل آية في سطر.")
        pieces = []
        for (surah, name), passage in zip(SURAH_SLUGS, raw.split("\r\n\r\n"), strict=True):
            text = surah_text(quran, surah)
            spelling = spelling_changes(passage, text)
            pieces.append(Piece(name, text, count, changes=changes + spelling, from_quran=True))
        return pieces
    if key in KURSI_ENTRIES:
        refuge, passage = raw.split("\r\n")
        ayah = quran[2, 255]
        changes = (
            "الآية من ملف تنزيل كما هي.",
            "الاستعاذة من الكتاب، في سطر وحدها قبل الآية.",
            *spelling_changes(passage, ayah),
        )
        return [Piece(slug, f"{refuge}\n{ayah}", count, changes=changes, from_quran=True)]
    if key == ("afterPrayer", 1):
        first, rest = take_bracket(raw, "ثَلَاثًا")
        split = "قُسم الذكر إلى خطوتين."
        return [
            Piece("istighfar", first, 3, changes=(split, "كلمة «ثلاثًا» التي بين القوسين صارت العدد 3.")),
            Piece("salam", drop_prefix(rest, "، "), 1, changes=(split,)),
        ]
    if key == ("afterPrayer", 4):
        phrases, tahlil = raw.split("\r\n")
        phrases = drop_final_bracket(phrases, "ثَلَاثًا وَثَلَاثِينَ مَرَّةً")
        tahlil = drop_final_bracket(tahlil, "مَرَّةً وَاحِدَةً")
        glorify, praise, magnify = phrases.split("، ")
        wrong, right = CORRECTIONS[key]
        split = "قُسم الذكر إلى أربع خطوات."
        thirty_three = "«ثلاثًا وثلاثين مرة» التي بين القوسين صارت العدد 33."
        without_and = "حُذفت واو العطف من أولها."
        return [
            Piece(
                "subhanallah", correct(glorify, wrong, right), 33,
                changes=(split, f"صُحح «{wrong}» إلى «{right}».", thirty_three),
            ),
            Piece("hamd", drop_prefix(praise, "وَ"), 33, changes=(split, without_and, thirty_three)),
            Piece("takbir", drop_prefix(magnify, "وَ"), 33, changes=(split, without_and, thirty_three)),
            Piece("tahlil", tahlil, 1, changes=(split, "«مرة واحدة» التي بين القوسين صارت العدد 1.")),
        ]
    if key in ONLY_AFTER:
        note, prayers, names = ONLY_AFTER[key]
        text = drop_final_bracket(raw, note)
        return [
            Piece(slug, text, count, prayers, (f"ما بين القوسين «{note}» صار شرطًا: يظهر بعد {names} فقط.",))
        ]
    if EDITORIAL.search(raw) or "\n" in raw:
        raise ContentError(f"{set_id} {number} has a note that no rule handles: {raw}")
    return [Piece(slug, raw, count)]


def source_pair(citation: tuple[str, ...], reference: str) -> dict[str, str]:
    for part in citation:
        if part not in reference:
            raise ContentError(f"the citation «{part}» is not in the book's reference: {reference}")
    arabic = " ".join(citation)
    names = "|".join(re.escape(name) for name in sorted(COLLECTIONS, key=len, reverse=True))
    place = r'(?: \d+/ \d+(?: و \d+)?| (?:"موارد" )?ب?رقم \d+)?'
    english: list[str] = []
    rest = arabic
    while True:
        match = re.match(rf"({names}){place}(?=$|،| و)", rest)
        if not match:
            raise ContentError(f"unknown source «{rest}» in: {reference}")
        name = COLLECTIONS[match.group(1)]
        if name not in english:
            english.append(name)
        rest = rest[match.end():]
        if not rest:
            return {"ar": arabic, "en": ", ".join(english)}
        rest = re.sub(r"^،? و", "", rest)


def letters_of(word: str, with_sukun: bool = False) -> list[tuple[str, frozenset[str]]]:
    letters: list[tuple[str, set[str]]] = []
    for character in nfc(word).replace("ٱ", "ا"):
        if character in IGNORED_IN_COMPARISON or (character == SUKUN and not with_sukun):
            continue
        if unicodedata.combining(character):
            if letters:
                letters[-1][1].add(character)
        else:
            letters.append((character, set()))
    for index in range(1, len(letters)):
        letter, marks = letters[index]
        before = letters[index - 1][1]
        if letter == "ا" and marks == {FATHATAN}:
            before.discard(FATHA)
        if letter == "ا" and marks and not before - {SHADDA}:
            before.update(marks)
            marks.clear()
    return [(letter, frozenset(marks)) for letter, marks in letters]


def skeleton(word: str) -> str:
    return "".join(letter for letter, _ in letters_of(word))


def mark_names(marks: frozenset[str]) -> str:
    return " و".join(MARK_NAMES[mark] for mark in MARK_NAMES if mark in marks) or "بلا حركة"


def describe(ours: str, theirs: str, indexes: list[int]) -> str:
    mine, other = letters_of(ours, with_sukun=True), letters_of(theirs, with_sukun=True)
    return "؛ ".join(
        f"{LETTER_NAMES[mine[index][0]]}: عندنا {mark_names(mine[index][1])}، وفي الثانية {mark_names(other[index][1])}"
        for index in indexes
    )


def compare(ours: str, theirs: str) -> Comparison:
    theirs = theirs.replace("ﷺ", " صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ ")
    our_words = list(WORD.finditer(ours))
    their_words = [match.group() for match in WORD.finditer(theirs)]
    result = Comparison()
    matcher = difflib.SequenceMatcher(
        None, [skeleton(match.group()) for match in our_words], [skeleton(word) for word in their_words], autojunk=False
    )
    for kind, start, end, other_start, other_end in matcher.get_opcodes():
        if kind != "equal":
            mine = " ".join(match.group() for match in our_words[start:end])
            result.letters.append((mine, " ".join(their_words[other_start:other_end])))
            result.spans += [match.span() for match in our_words[start:end]]
            continue
        for mine, other in zip(our_words[start:end], their_words[other_start:other_end]):
            pairs = [
                (index, marks, other_marks)
                for index, ((_, marks), (_, other_marks)) in enumerate(zip(letters_of(mine.group()), letters_of(other)))
                if marks != other_marks
            ]
            if not pairs:
                continue
            row = (mine.group(), other, describe(mine.group(), other, [index for index, _, _ in pairs]))
            if all(other_marks < marks for _, marks, other_marks in pairs):
                result.missing_there.append(row)
                continue
            result.spans.append(mine.span())
            if all(marks < other_marks for _, marks, other_marks in pairs):
                result.missing_here.append(row)
            else:
                result.conflicts.append(row)
    return result


def reference_items(reference: str) -> tuple[str, ...]:
    unmarked = "".join(character for character in nfc(reference) if not unicodedata.combining(character))
    unmarked = unmarked.replace("أبي داود", "أبو داود").replace("ابن ماجة", "ابن ماجه")
    return tuple(
        dict.fromkeys(
            f"{match['volume']}/ {match['page']}" if match["volume"] else match.group()
            for match in REFERENCE_ITEM.finditer(unmarked)
        )
    )


def reference_differences(ours: str, theirs: str) -> tuple[tuple[str, ...], tuple[str, ...]]:
    here, there = reference_items(ours), reference_items(theirs)
    return tuple(item for item in here if item not in there), tuple(item for item in there if item not in here)


def build_entries(
    chapter: Chapter, book: dict, second: dict[int, dict], quran: dict[tuple[int, int], str]
) -> list[BookEntry]:
    adhkar = book[nfc(chapter.book_title)]["Adhkar"]
    if len(adhkar) != len(chapter.entries):
        raise ContentError(f"{chapter.set_id}: the book has {len(adhkar)} entries, the table {len(chapter.entries)}")
    result = []
    for number, (entry, item) in enumerate(zip(chapter.entries, adhkar), start=1):
        raw, count, reference = item["Text"], item["Count"], item["Reference"]
        pieces = split_entry(chapter.set_id, number, entry.slug, raw, count, quran)
        if len(pieces) != len(entry.second):
            raise ContentError(f"{chapter.set_id} {number}: {len(pieces)} steps, {len(entry.second)} second copies")
        source = source_pair(entry.citation, reference)
        steps = tuple(
            Step(
                f"{chapter.set_id}-{number}-{piece.slug}", piece, source,
                compare(piece.text, second[order]["content"]) if order else None,
            )
            for piece, order in zip(pieces, entry.second)
        )
        if chapter.set_id == "afterPrayer":
            result.append(BookEntry(number, raw, count, reference, steps))
            continue
        other = second[entry.second[0] or 0]
        result.append(
            BookEntry(
                number, raw, count, reference, steps,
                (count, other["count"]) if other["count"] != count else None,
                other["source"],
                reference_differences(reference, f"{other['source']}\n{other['fadl']}"),
            )
        )
    return result


def word_spans(text: str, word: str) -> list[tuple[int, int]]:
    return [match.span() for match in WORD.finditer(text) if nfc(match.group()) == nfc(word)]


def letter_count(text: str) -> int:
    return sum(unicodedata.category(character) == "Lo" for character in text)


def check(content: dict[str, list[BookEntry]], second: dict[int, dict]) -> None:
    entries = {step.id: entry for chapter in content.values() for entry in chapter for step in entry.steps}
    steps = {step.id: step for chapter in content.values() for entry in chapter for step in entry.steps}
    if len(steps) != sum(len(entry.steps) for chapter in content.values() for entry in chapter):
        raise ContentError("two steps share an ID")
    for step in steps.values():
        if EDITORIAL.search(step.piece.text) or step.piece.text != step.piece.text.strip() or step.piece.count < 1:
            raise ContentError(f"{step.id} is not clean: {step.piece.text!r} x{step.piece.count}")
    reminders = [steps[reminder].piece.text for reminder in REMINDERS]
    if len(set(reminders)) != len(reminders):
        raise ContentError("a reminder phrase is listed twice")
    for text in reminders:
        if letter_count(text) > REMINDER_LETTER_LIMIT:
            raise ContentError(f"a reminder phrase has {letter_count(text)} letters: {text}")
    unchecked = {step.id for step in steps.values() if step.comparison is None}
    if unchecked != set(UNCHECKED):
        raise ContentError(f"steps with no second copy do not match the listed ones: {unchecked ^ set(UNCHECKED)}")
    quotable = {step_id: f"{step.piece.text}\n{entries[step_id].raw_reference}" for step_id, step in steps.items()}
    for order, item in second.items():
        quotable[f"second-{order}"] = f"{item['content']}\n{item['count_description']}\n{item['source']}"
    for point in DECISIONS + CHOICES:
        for step_id in point.steps:
            if step_id not in steps:
                raise ContentError(f"«{point.title}» names an unknown step {step_id}")
        for origin, literal in point.evidence:
            if nfc(literal) not in nfc(quotable[origin]):
                raise ContentError(f"«{point.title}» quotes «{literal}», which is not in {origin}")
        for step_id, word in point.marked:
            if not word_spans(steps[step_id].piece.text, word):
                raise ContentError(f"«{point.title}» marks «{word}», which is not in {step_id}")


def approved_step(step: Step, second_text: str | None) -> Step:
    piece, source = step.piece, step.source
    for wrong, right in VOWELS.get(step.id, ()):
        note = f"صُححت الحركات بموافقتك: «{wrong.strip('،')}» صارت «{right.strip('،')}»."
        piece = replace(piece, text=revowel(piece.text, wrong, right), changes=(*piece.changes, note))
    if step.id in PRINTED:
        printed, pages = PRINTED[step.id]
        added = "أُضيفت «[ثلاثًا]»، و" if PRINTED_REPEAT in printed else ""
        note = f"{added}ضُبط السكون وعلامات الترقيم على الطبعة 42 من الكتاب، ص {pages}. وكان قبلها: {piece.text}"
        piece = replace(piece, text=as_printed(piece.text, printed), changes=(*piece.changes, note))
    if step.id in SOURCES:
        source = source_pair((SOURCES[step.id],), SOURCES[step.id])
        page = SOURCE_PAGES.get(piece.slug)
        if page:
            note = f"المصدر كما في الطبعة 42، ص {page}. وكان قبلها: {step.source['ar']}"
            piece = replace(piece, changes=(*piece.changes, note))
    comparison = compare(piece.text, second_text) if second_text is not None else None
    return Step(step.id, piece, source, comparison)


def with_decisions(content: dict[str, list[BookEntry]], second: dict[int, dict]) -> dict[str, list[BookEntry]]:
    step_ids = {step.id for entries in content.values() for entry in entries for step in entry.steps}
    unknown = {*REMOVED, *VOWELS, *SOURCES, *PRINTED} - step_ids
    if unknown:
        raise ContentError(f"decisions name unknown steps: {unknown}")
    if set(REMOVED) & set(REMINDERS):
        raise ContentError("a removed step is a reminder phrase")
    result = {}
    for chapter in CHAPTERS:
        entries = []
        for entry, listed in zip(content[chapter.set_id], chapter.entries, strict=True):
            steps = tuple(
                approved_step(step, second[order]["content"] if order else None)
                for step, order in zip(entry.steps, listed.second, strict=True)
                if step.id not in REMOVED
            )
            if steps:
                entries.append(replace(entry, steps=steps))
        result[chapter.set_id] = entries
    return result


def usual_names(surahs: list[dict[str, str]]) -> list[dict[str, str]]:
    missing = set(SURAH_NAMES) - {name["ar"] for name in surahs}
    if missing:
        raise ContentError(f"surahs to respell are not in the file: {missing}")
    return [{**name, "ar": SURAH_NAMES.get(name["ar"], name["ar"])} for name in surahs]


def to_json(value: object) -> str:
    return json.dumps(value, ensure_ascii=False, indent=2) + "\n"


def adhkar_json(content: dict[str, list[BookEntry]], notice: str) -> str:
    def step_json(step: Step) -> dict:
        value = {"id": step.id, "text": step.piece.text, "count": step.piece.count, "source": step.source}
        if step.piece.only_after:
            value["onlyAfter"] = list(step.piece.only_after)
        return value

    return to_json(
        {
            "notice": {"adhkar": HISN_NOTICE, "quran": notice},
            "sets": {
                set_id: [step_json(step) for entry in entries for step in entry.steps]
                for set_id, entries in content.items()
            },
            "reminders": list(REMINDERS),
            "tasbeeh": list(TASBEEH),
        }
    )


def pages_json(surahs: list[dict[str, str]], pages: list[int]) -> str:
    return (
        '{\n  "notice": ' + json.dumps(METADATA_NOTICE)
        + ',\n  "surahs": [\n    '
        + ",\n    ".join(json.dumps(name, ensure_ascii=False) for name in surahs)
        + '\n  ],\n  "pages": ' + json.dumps(pages) + "\n}\n"
    )


STYLE = """
:root{color-scheme:light dark;--bg:#f7f5f0;--card:#fffefb;--ink:#23211d;--soft:#6b665c;--line:#e2ddd1;--accent:#1d6b57;--accent-bg:#e4f0ea;--warn:#8a5200;--warn-bg:#fbeed6;--mark:#ffe2a8}
@media (prefers-color-scheme:dark){:root{--bg:#141513;--card:#1d1f1c;--ink:#ecebe5;--soft:#a5a398;--line:#33352f;--accent:#7fcab1;--accent-bg:#1c302a;--warn:#f0bd6c;--warn-bg:#352a17;--mark:#6a4b12}}
*{box-sizing:border-box}
html{-webkit-text-size-adjust:100%;scroll-padding-top:12px}
body{margin:0;background:var(--bg);color:var(--ink);font:17px/1.75 -apple-system,"SF Arabic","Segoe UI","Noto Sans Arabic",Tahoma,sans-serif;overflow-wrap:anywhere}
main{max-width:760px;margin:0 auto;padding:28px 16px 80px}
h1{font-size:28px;line-height:1.4;margin:0 0 8px}
h2{font-size:22px;margin:52px 0 6px;padding-top:18px;border-top:2px solid var(--line)}
h3{font-size:18px;line-height:1.6;margin:0}
p{margin:8px 0}
a{color:var(--accent)}
nav{display:flex;flex-wrap:wrap;gap:8px;margin:18px 0}
nav a{border:1px solid var(--line);border-radius:99px;padding:5px 14px;text-decoration:none;background:var(--card);font-size:15px}
.soft{color:var(--soft);font-size:15px}
.card{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:16px;margin:14px 0}
.point{border-inline-start:5px solid var(--warn)}
.choice{border-inline-start:5px solid var(--accent)}
dl{margin:10px 0 0}
dt{color:var(--soft);font-size:14px;margin-top:8px}
dd{margin:0}
.proposal{font-weight:600}
.where{display:flex;flex-wrap:wrap;gap:4px 14px;font-size:15px;margin-top:10px}
.head{display:flex;flex-wrap:wrap;gap:6px 10px;align-items:baseline;justify-content:space-between}
.step+.step{border-top:1px dashed var(--line);margin-top:18px;padding-top:16px}
.dhikr{font-family:"Geeza Pro","Al Nile","Noto Naskh Arabic","Traditional Arabic",serif;font-size:25px;line-height:2.1;white-space:pre-line;margin:8px 0 10px}
.dhikr mark,.phrase mark{background:var(--mark);color:inherit;border-radius:5px;padding:0 2px}
.facts{display:grid;grid-template-columns:auto 1fr;gap:2px 12px;font-size:16px;margin:0}
.facts dt,.facts dd{margin:0;font-size:16px}
.tag{display:inline-block;border-radius:7px;padding:1px 9px;font-size:14px;background:var(--accent-bg);color:var(--accent)}
.tag.ask{background:var(--warn-bg);color:var(--warn);text-decoration:none}
.ltr{direction:ltr;unicode-bidi:isolate}
.changes,.diffs{margin:10px 0 0;padding-inline-start:22px;font-size:16px}
.diffs b{font-family:"Geeza Pro","Noto Naskh Arabic",serif;font-size:20px;font-weight:400}
.book{margin-top:14px;padding-top:10px;border-top:1px solid var(--line);font-size:15px;color:var(--soft)}
.book p{margin:4px 0;white-space:pre-line}
.names{columns:2;column-gap:24px;font-size:15px;padding-inline-start:34px;margin:12px 0}
.phrases{list-style:none;padding:0;margin:12px 0}
.phrases li{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:8px 14px;margin:8px 0}
.phrase{font-family:"Geeza Pro","Noto Naskh Arabic",serif;font-size:21px;line-height:1.9;display:block}
.notice{direction:ltr;text-align:left;white-space:pre-wrap;font:12px/1.55 ui-monospace,Menlo,monospace;color:var(--soft)}
@media (min-width:640px){.names{columns:3}}
@media print{body{background:#fff}.card{break-inside:avoid}}
""".strip()


def escaped(text: str) -> str:
    return html.escape(text, quote=False)


def highlighted(text: str, spans: list[tuple[int, int]]) -> str:
    parts, position = [], 0
    for start, end in sorted(set(spans)):
        parts += [escaped(text[position:start]), "<mark>", escaped(text[start:end]), "</mark>"]
        position = end
    return "".join(parts) + escaped(text[position:])


def plain_lines(text: str) -> str:
    return "\n".join(" ".join(line.split()) for line in text.splitlines() if line.strip())


def linked(text: str, labels: dict[str, str]) -> str:
    def link(match: re.Match[str]) -> str:
        step_id = match.group(1)
        if step_id not in labels:
            raise ContentError(f"the page links to an unknown step {step_id}")
        return f'<a href="#{step_id}">{labels[step_id]}</a>'

    return STEP_LINK.sub(link, escaped(text))


def bullets(items: tuple[str, ...], labels: dict[str, str]) -> str:
    return "".join(f"<li>{linked(item, labels)}</li>" for item in items)


def counted_adhkar(count: int) -> str:
    return f"{count} {'أذكار' if 3 <= count <= 10 else 'ذكرًا'}"


def point_card(number: int, point: Point, kind: str, labels: dict[str, str]) -> str:
    links = "".join(f'<a href="#{step_id}">{labels[step_id]}</a>' for step_id in point.steps if step_id in labels)
    question = ""
    if point.question:
        question = (
            f'<dt>السؤال، وجوابه في الكتاب المطبوع</dt><dd class="proposal">{linked(point.question, labels)}</dd>'
            f'<dt>جواب الكتاب المطبوع</dt><dd class="proposal">{linked(point.answer, labels)}</dd>'
        )
    where = f'<div class="where">{links}</div>' if links else ""
    later = ""
    if point.later:
        later = f'<dt>قرار لاحق، {PRINTED_APPROVAL_DATE}</dt><dd class="proposal">{linked(point.later, labels)}</dd>'
    return (
        f'<article class="card {kind}" id="p{number}"><h3>{number}. {linked(point.title, labels)}</h3><dl>'
        f"<dt>الموجود قبل قرارك</dt><dd>{linked(point.now, labels)}</dd>"
        f"<dt>السبب</dt><dd>{linked(point.why, labels)}</dd>"
        f'<dt>اقتراحي</dt><dd class="proposal">{linked(point.proposal, labels)}</dd>{question}<dt>القرار</dt><dd class="proposal">موافق على الاقتراح، ونُفّذ.</dd>{later}</dl>{where}</article>'
    )


def comparison_html(step: Step, chapter_id: str) -> str:
    comparison = step.comparison
    if comparison is None:
        return '<p class="soft">النسخة الثانية: ليس فيها هذا الذكر. قورن بصور الطبعة 42 من الكتاب.</p>'
    origin = " (قورن النص وحده، لا المصدر، بالذكر نفسه في الصباح والمساء)" if chapter_id == "afterPrayer" else ""
    if step.piece.from_quran:
        origin += "، والفرق في الرسم أو البسملة فقط"
    rows = []
    for ours, theirs in comparison.letters:
        here = f"<b>{escaped(ours)}</b>" if ours else "لا شيء"
        there = f"<b>{escaped(theirs)}</b>" if theirs else "لا شيء"
        rows.append(f"<li>حروف مختلفة: عندنا {here}، وفي الثانية {there}</li>")
    for title, differences in (("حركة مختلفة", comparison.conflicts), ("حركة ناقصة عندنا", comparison.missing_here)):
        for ours, theirs, description in differences:
            rows.append(
                f"<li>{title}: عندنا <b>{escaped(ours)}</b>، وفي الثانية <b>{escaped(theirs)}</b>"
                f"<br><span class=\"soft\">{escaped(description)}</span></li>"
            )
    if comparison.missing_there:
        words = "، ".join(f"<b>{escaped(theirs)}</b>" for _, theirs, _ in comparison.missing_there)
        rows.append(f"<li>حركات ناقصة في النسخة الثانية وحدها: {words}</li>")
    if not rows:
        return f'<p class="soft">النص مطابق للنسخة الثانية{origin}.</p>'
    return f'<p class="soft">فروق النص عن النسخة الثانية{origin}:</p><ul class="diffs">{"".join(rows)}</ul>'


def step_html(step: Step, position: int, total: int, chapter_id: str, asks: dict[str, list[int]]) -> str:
    tags = [f'<a class="tag ask" href="#p{number}">النقطة {number}</a>' for number in asks.get(step.id, [])]
    if step.piece.only_after:
        names = {"fajr": "الفجر", "maghrib": "المغرب"}
        tags.append(f'<span class="tag">بعد {" و".join(names[prayer] for prayer in step.piece.only_after)} فقط</span>')
    notes = (NOTES[step.id],) if step.id in NOTES else ()
    changes = "".join(f"<li>{escaped(change)}</li>" for change in step.piece.changes + notes)
    changed = f'<ul class="changes">{changes}</ul>' if changes else ""
    spans = list(step.comparison.spans) if step.comparison and not step.piece.from_quran else []
    for point in DECISIONS + CHOICES:
        for step_id, word in point.marked:
            if step_id == step.id:
                spans += word_spans(step.piece.text, word)
    return (
        f'<div class="step" id="{step.id}"><div class="head"><strong>الخطوة {position} من {total}</strong>'
        f'<span>{" ".join(tags)}</span></div>'
        f'<div class="dhikr">{highlighted(step.piece.text, spans)}</div>'
        f'<dl class="facts"><dt>العدد</dt><dd>{step.piece.count}</dd>'
        f'<dt>المصدر</dt><dd>{escaped(step.source["ar"])}<br><span class="ltr">{escaped(step.source["en"])}</span></dd></dl>'
        f'{changed}{comparison_html(step, chapter_id)}</div>'
    )


def entry_html(entry: BookEntry, first: int, total: int, chapter_id: str, asks: dict[str, list[int]]) -> str:
    steps = "".join(
        step_html(step, first + offset, total, chapter_id, asks) for offset, step in enumerate(entry.steps)
    )
    original = ""
    if any(step.piece.changes for step in entry.steps):
        original = f"<p>النص في نسخة الكتاب (العدد {entry.raw_count}):\n{escaped(plain_lines(entry.raw_text))}</p>"
    warnings = ""
    if entry.count_differs:
        warnings += f"<p>العدد مختلف: عندنا {entry.count_differs[0]}، وفي الثانية {entry.count_differs[1]}.</p>"
    second_reference = ""
    if entry.second_reference is not None:
        here, there = ("، ".join(side) for side in entry.reference_differences)
        difference = "الكتب والأرقام نفسها في النسختين." if not here and not there else ""
        if here:
            difference += f"في نسخة الكتاب وحدها: {here}. "
        if there:
            difference += f"في النسخة الثانية وحدها: {there}."
        second_reference = (
            f"<p>المصدر في النسخة الثانية:\n{escaped(plain_lines(entry.second_reference))}</p>"
            f"<p><strong>مقارنة المصدر:</strong> {escaped(difference.strip())}</p>"
        )
    return (
        f'<article class="card">{steps}'
        f'<div class="book">{original}{warnings}'
        f"<p>المصدر والفضل كما في نسخة الكتاب:\n{escaped(plain_lines(entry.raw_reference))}</p>{second_reference}</div></article>"
    )


def review_html(content: dict[str, list[BookEntry]], surahs: list[dict[str, str]], notice: str) -> str:
    titles = {chapter.set_id: chapter.title for chapter in CHAPTERS}
    points = DECISIONS + CHOICES
    asks: dict[str, list[int]] = {}
    for number, point in enumerate(points, start=1):
        for step_id in point.steps:
            asks.setdefault(step_id, []).append(number)
    short = {"morning": "في الصباح", "evening": "في المساء", "afterPrayer": "بعد الصلاة"}
    totals = {set_id: sum(len(entry.steps) for entry in entries) for set_id, entries in content.items()}
    steps = {step.id: step for entries in content.values() for entry in entries for step in entry.steps}
    labels: dict[str, str] = {}
    sections = []
    for set_id, entries in content.items():
        position, cards = 1, []
        for entry in entries:
            cards.append(entry_html(entry, position, totals[set_id], set_id, asks))
            for step in entry.steps:
                labels[step.id] = f"الخطوة {position} {short[set_id]}"
                position += 1
        sections.append(
            f'<h2 id="{set_id}">{titles[set_id]}</h2>'
            f'<p class="soft">{totals[set_id]} خطوة من {counted_adhkar(len(entries))}.</p>{"".join(cards)}'
        )
    decisions = "".join(point_card(n, p, "point", labels) for n, p in enumerate(DECISIONS, start=1))
    choices = "".join(point_card(n, p, "choice", labels) for n, p in enumerate(CHOICES, start=len(DECISIONS) + 1))
    reminders = "".join(
        f'<li><span class="phrase">{escaped(steps[step_id].piece.text)}</span>'
        f'<a class="soft" href="#{step_id}">{labels[step_id]}</a></li>'
        for step_id in REMINDERS
    )
    tasbeeh = "".join(f'<li><span class="phrase">{escaped(text)}</span></li>' for text in TASBEEH)
    names = "".join(f'<li>{escaped(name["ar"])} <span class="ltr soft">{escaped(name["en"])}</span></li>' for name in surahs)
    asked = " و".join(str(number) for number, point in enumerate(points, start=1) if point.question)
    editions = "".join(f'<li><a href="{url}">{escaped(name)}</a></li>' for name, url in PRINTED_EDITIONS)
    compared = [step for set_id in ("morning", "evening") for entry in content[set_id] for step in entry.steps]
    same_letters = sum(not step.comparison.letters for step in compared if step.comparison)
    return f"""<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>مراجعة أذكار سكينة</title>
<style>
{STYLE}
</style>
</head>
<body>
<main>
<h1>مراجعة أذكار سكينة</h1>
<p>هنا كل نص ديني سيظهر في التطبيق: {totals["morning"]} خطوة للصباح، و{totals["evening"]} للمساء، و{totals["afterPrayer"]} بعد الصلاة. لا يتغير نص منها قبل موافقتك.</p>
<p>وافقتَ يوم 24 ديسمبر 2026 على اقتراحات النقاط كلها من 1 إلى {len(points)}، إلا النقاط {asked}. ويوم 29 ديسمبر 2026 وافقتَ على هذه أيضًا، بعد أن أجابت عنها صور <a href="#sources">خمس طبعات</a> من الكتاب.</p>
<p>لا نقطة مفتوحة الآن. قورنت خطوات بعد الصلاة بصور الكتاب المطبوع، إلا القرآن فنصه من تنزيل. وقورن الصباح والمساء بالنسخة الثانية، ثم بصور الطبعة 42، ص 54 إلى 68، إلا القرآن أيضًا، ووافقتَ على <a href="#printed">أربعة تعديلات</a> منها يوم {PRINTED_APPROVAL_DATE}. المطبوع يجمع الصباح والمساء في باب واحد ويذكر لفظ المساء في الهامش، وأرقام الخطوات هنا ترتيب التطبيق، لا أرقام الكتاب.</p>
<nav><a href="#decisions">النقاط والقرارات</a><a href="#printed">الصباح والمساء والكتاب المطبوع</a><a href="#changes">ما تغيّر</a><a href="#morning">الصباح</a><a href="#evening">المساء</a><a href="#afterPrayer">بعد الصلاة</a><a href="#phrases">العبارات القصيرة</a><a href="#surahs">السور</a></nav>

<h2 id="decisions">النقاط والقرارات</h2>
<p>في هذه النقاط خطأ محتمل أو أمر لم أستطع التحقق منه. وكل ما تغيّر عن الكتاب مجموع في قسم <a href="#changes">ما تغيّر عن نسخة الكتاب</a>.</p>
{decisions}
<h2 id="choices">اختيارات</h2>
<p>هذه نفذتها بطريقة معينة، ولا أرى فيها خطأ. يمكنك تغييرها في أي وقت.</p>
{choices}
<h2 id="printed">الصباح والمساء والكتاب المطبوع</h2>
<p>قورنت الخطوات بصور الطبعة 42، ووافقتَ على هذه التعديلات الأربعة يوم {PRINTED_APPROVAL_DATE}. أرقام الصفحات هي المطبوعة.</p>
<ol>
{bullets(PRINTED_APPROVALS, labels)}
</ol>
<h3>ما يختلف فيه التطبيق عن صورة الصفحة</h3>
<ul>
{bullets(PRINTED_LIMITS, labels)}
</ul>
<h2 id="changes">ما تغيّر عن نسخة الكتاب</h2>
<ul>
{bullets(CHANGES, labels)}
</ul>
<p>كل نص آخر منقول حرفًا وحركة من نسخة الكتاب الرقمية. ومنه «حسبي الله…» في الصباح والمساء: هو آخر الآية 129 من سورة التوبة، وبقي بإملاء الكتاب.</p>
<h3>كيف قارنت بالنسخة الثانية</h3>
<p>قارنت خطوات الصباح والمساء كلمة كلمة. في {same_letters} من {len(compared)} خطوة الحروف كلها واحدة. الباقي آية الكرسي والسور الثلاث، والفرق فيها رسم بعض الكلمات ووجود البسملة.</p>
<p>الكلمة المظللة في النص تختلف حركتها عن النسخة الثانية، والخطأ قد يكون في الثانية لا عندنا، أو هي مذكورة في نقطة تحتاج قرارك. وتحت كل ذكر في الصباح والمساء مصدره في النسختين والكتب والأرقام التي في إحداهما وحدها. لم أحسب هذه فروقًا، لأنها طريقة كتابة: علامة السكون، وعلامات الترقيم، ومكان الفتحة في «لَا» و«لاَ»، ومكان التنوين في «عِلْمًا» و«عِلْماً»، وعلامات الرسم العثماني، وكتابة «ﷺ» رمزًا أو كلمات.</p>
<h3>أخطاء في نسخة الكتاب لا تظهر في التطبيق</h3>
<ul>
{bullets(UNUSED_ERRORS, labels)}
</ul>

{"".join(sections)}
<h2 id="phrases">العبارات القصيرة</h2>
<h3>عبارات التذكير</h3>
<ul class="phrases">{reminders}</ul>
<h3>عبارات السبحة</h3>
<ul class="phrases">{tasbeeh}</ul>
<h2 id="surahs">أسماء السور</h2>
<p>يعرض التطبيق مع رقم الصفحة اسم سورة أول آية فيها. فصفحة 604 تعرض «الإخلاص»، وفيها الفلق والناس أيضًا.</p>
<ol class="names">{names}</ol>
<h2 id="sources">من أين جاءت النصوص</h2>
<ul>
<li>نسخة الكتاب: <a href="https://github.com/asellam/HisnElMuslim">HisnElMuslim</a>، كتبها عبد الله سلام من الكتاب المطبوع. رخصة MIT.</li>
<li>النسخة الثانية، للمقارنة فقط: <a href="https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB">Morning-And-Evening-Adhkar-DB</a>. رخصة MIT.</li>
<li>صور الكتاب المطبوع، للمراجعة فقط:<ul>{editions}</ul></li>
<li>نص القرآن وأسماء السور وبدايات الصفحات: <a href="https://tanzil.net">مشروع تنزيل</a>. رخصة CC BY 3.0. غيّرنا إملاء ستة أسماء سور للعرض.</li>
</ul>
<pre class="notice">{escaped(notice)}</pre>
</main>
</body>
</html>
"""


def build(texts: dict[str, str]) -> dict[str, str]:
    book = {nfc(title): chapter for title, chapter in json.loads(texts["hisn"]).items()}
    second = {item["order"]: item for item in json.loads(texts["second"])}
    quran = parse_quran(texts["quran"])
    notice = quran_notice(texts["quran"])
    surahs, pages = parse_quran_data(texts["quran-data"])
    surahs = usual_names(surahs)
    content = {chapter.set_id: build_entries(chapter, book, second, quran) for chapter in CHAPTERS}
    check(content, second)
    content = with_decisions(content, second)
    return {
        ADHKAR_PATH: adhkar_json(content, notice),
        PAGES_PATH: pages_json(surahs, pages),
        REVIEW_PATH: review_html(content, surahs, notice),
    }


def main(arguments: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    for name, origin in ORIGINS.items():
        parser.add_argument(f"--{name}", type=Path, required=True, help=origin.replace("%", "%%"))
    parser.add_argument("--out", type=Path, default=Path(__file__).resolve().parents[2], help="repository root")
    options = parser.parse_args(arguments)
    texts = {name: read_pinned(getattr(options, name.replace("-", "_")), sha256) for name, sha256 in PINNED.items()}
    for path, text in build(texts).items():
        target = options.out / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(text, encoding="utf-8", newline="\n")
    for path in (options.out / ADHKAR_PATH, options.out / PAGES_PATH):
        print(f"{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.name}")


if __name__ == "__main__":
    try:
        main()
    except ContentError as error:
        sys.exit(f"error: {error}")
