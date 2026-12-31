# MedQuest

تطبيق آيفون أصلي (SwiftUI) **بالإنجليزية بالكامل (LTR)** لتعلم الطب بدروس قصيرة: 8 مواد، مسار متعرج،
XP وجواهر وقلوب وسلسلة أيام، مراجعة متباعدة، إنجازات، ودوري أسبوعي محلي.
الهوية مستوحاة من ألوان صورة UMST University Rwanda (أسود/أحمر/أبيض) وكل
الرسوم أصلية. كل البيانات محفوظة على الجهاز فقط.

## البناء (Codemagic)
1. أنشئ مستودع GitHub باسم `medquest-ios` واختره في GitHub App.
2. في Codemagic: Add application ← اختر المستودع ← workflow `ios-unsigned` ← Start new build.
3. نزّل `MedQuest-unsigned.zip` إلى Files، أعد تسميته `.ipa` دون فك الضغط، ثم وقّعه وثبّته بنفسك.
