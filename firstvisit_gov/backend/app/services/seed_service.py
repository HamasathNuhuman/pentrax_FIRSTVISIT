from datetime import date, time, timedelta
from sqlalchemy.orm import Session

from app.models.models import (
    AppointmentSlot,
    Service,
    ServiceCentre,
    ServiceQuestion,
    ServiceRequirement,
)

SERVICES_SEED = [
    {
        "slug": "nic-address-change",
        "code": "NIC",
        "name_en": "NIC Address Change",
        "name_si": "ජාතික හැඳුනුම්පතේ ලිපිනය වෙනස් කිරීම",
        "name_ta": "தேசிய அடையாள அட்டை முகவரி மாற்றம்",
        "category": "Identity & Civil Registration",
        "description_en": (
            "Illustrative preparation guide for updating your permanent residential address on your "
            "Sri Lankan National Identity Card (NIC). Organize proof of residence, Grama Niladhari "
            "certification, and identity copies before visiting the relevant office."
        ),
        "description_si": (
            "ඔබගේ ශ්‍රී ලංකා ජාතික හැඳුනුම්පතේ ස්ථිර ලිපිනය යාවත්කාලීන කිරීම සඳහා පූර්ව සූදානම් මාර්ගෝපදේශය. "
            "ලිපිනය තහවුරු කරන ලියකියවිලි සහ ග්‍රාම නිලධාරී සහතිකය කල්තියා සූදානම් කරගන්න."
        ),
        "description_ta": (
            "உங்கள் இலங்கை தேசிய அடையாள அட்டையில் நிரந்தர முகவரியை புதுப்பிப்பதற்கான தயாரிப்பு வழிகாட்டி. "
            "வசிப்பிட ஆதாரம் மற்றும் கிராம அலுவலர் சான்றிதழை முன்கூட்டியே தயார் செய்யவும்."
        ),
        "preparation_steps_json": [
            "Obtain an illustrative NIC Amendment Application Form (Form D.R.P./1/7/8) from your Grama Niladhari or Divisional Secretariat.",
            "Collect recent proof of new residential address (utility bill, electoral register extract, or tenancy agreement).",
            "Have your application certified by the area Grama Niladhari and countersigned by the Divisional Secretary.",
            "Prepare ICAO-compliant studio photographs (digital photo receipt where applicable).",
            "Bring your current NIC, certified birth certificate, and supporting documents for your appointment."
        ],
        "estimated_duration_mins": 14,
        "official_source_hint": "Verify exact official requirements with the Department for Registration of Persons (drp.gov.lk) or your local Divisional Secretariat.",
        "readiness_threshold_pct": 65,
        "icon_name": "badge",
        "questions": [
            {
                "question_key": "residence_type",
                "question_en": "What is your living arrangement at the new address?",
                "question_si": "නව ලිපිනයේ ඔබගේ පදිංචි ස්වභාවය කුමක්ද?",
                "question_ta": "புதிய முகவரியில் உங்கள் வசிப்பிட நிலை என்ன?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "owned", "label_en": "Own House / Family Property", "label_si": "ස්වන්ත / පවුලේ නිවස", "label_ta": "சொந்த / குடும்ப வீடு"},
                    {"value": "rented", "label_en": "Rented / Leased Property", "label_si": "කුලී / බදු නිවස", "label_ta": "வாடகை / குத்தகை வீடு"},
                    {"value": "spouse", "label_en": "Moved After Marriage", "label_si": "විවාහයෙන් පසු පදිංචිය", "label_ta": "திருமணத்திற்குப் பின் குடியேற்றம்"}
                ],
                "help_text_en": "Determines whether a tenancy agreement or marriage certificate is needed.",
                "sort_order": 1,
            },
            {
                "question_key": "has_existing_nic",
                "question_en": "Do you currently hold your existing NIC card in good condition?",
                "question_si": "ඔබ සතුව දැනට පවතින ජාතික හැඳුනුම්පත හොඳ තත්ත්වයෙන් තිබේද?",
                "question_ta": "உங்கள் தற்போதைய தேசிய அடையாள அட்டை நல்ல நிலையில் உள்ளதா?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "yes", "label_en": "Yes, I have my existing NIC", "label_si": "ඔව්, මා සතුව තිබේ", "label_ta": "ஆம், என்னிடம் உள்ளது"},
                    {"value": "lost", "label_en": "No, it was lost or damaged", "label_si": "නැත, නැතිවී හෝ හානි වී ඇත", "label_ta": "இல்லை, தொலைந்தது அல்லது சேதமடைந்தது"}
                ],
                "help_text_en": "Lost cards typically require a police complaint extract.",
                "sort_order": 2,
            },
            {
                "question_key": "urgency_mode",
                "question_en": "Are you planning for normal service or one-day service?",
                "question_si": "ඔබ සාමාන්‍ය සේවාව හෝ එක්දින සේවාව සඳහා සූදානම් වන්නේද?",
                "question_ta": "சாதாரண சேவையா அல்லது ஒருநாள் சேவையா?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "normal", "label_en": "Normal Service", "label_si": "සාමාන්‍ය සේවාව", "label_ta": "சாதாரண சேவை"},
                    {"value": "one_day", "label_en": "One-Day Service", "label_si": "එක්දින සේවාව", "label_ta": "ஒருநாள் சேவை"}
                ],
                "help_text_en": "One-day service may require additional fee receipt preparation.",
                "sort_order": 3,
            },
        ],
        "requirements": [
            {
                "code": "NIC_CURRENT",
                "title_en": "Current National Identity Card (NIC)",
                "title_si": "දැනට පවතින ජාතික හැඳුනුම්පත",
                "title_ta": "தற்போதைய தேசிய அடையாள அட்டை",
                "description_en": "Clear scan/copy of both sides of your existing Sri Lankan NIC showing NIC number and name.",
                "description_si": "ඔබගේ දැනට පවතින ජාතික හැඳුනුම්පතේ දෙපැත්තේම පැහැදිලි පිටපතක්.",
                "description_ta": "உங்கள் தற்போதைய அடையாள அட்டையின் இருபுறங்களின் தெளிவான நகல்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["identity", "nic", "national", "sri lanka", "name", "address"],
                "required_fields_json": ["Full Name", "NIC Number", "Date of Birth"],
                "sort_order": 1,
            },
            {
                "code": "NIC_GN_CERT",
                "title_en": "Grama Niladhari Residence Certificate",
                "title_si": "ග්‍රාම නිලධාරී පදිංචි සහතිකය",
                "title_ta": "கிராம அலுவலர் வசிப்பிடச் சான்றிதழ்",
                "description_en": "Residence confirmation signed by your area Grama Niladhari and countersigned by the Divisional Secretariat.",
                "description_si": "ප්‍රදේශයේ ග්‍රාම නිලධාරී අත්සන් කර ප්‍රාදේශීය ලේකම් කාර්යාලයෙන් සහතික කළ ලිපිය.",
                "description_ta": "கிராம அலுவலர் கையொப்பமிட்டு பிரதேச செயலகத்தால் உறுதிப்படுத்தப்பட்ட சான்றிதழ்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["grama", "niladhari", "residence", "address", "divisional", "certified"],
                "required_fields_json": ["Applicant Name", "New Address", "GN Division", "Signature/Stamp"],
                "sort_order": 2,
            },
            {
                "code": "NIC_UTILITY_BILL",
                "title_en": "Proof of New Address (Utility Bill / Electoral Extract)",
                "title_si": "නව ලිපිනය තහවුරු කිරීම (විදුලි/ජල බිල්පත)",
                "title_ta": "புதிய முகவரி ஆதாரம் (மின்சார/தண்ணீர் பில்)",
                "description_en": "Recent electricity, water, or telecom bill (within 3 months) or electoral register extract showing the new address.",
                "description_si": "මාස 3ක් ඇතුළත නිකුත් කළ විදුලි/ජල බිල්පතක් හෝ ඡන්ද හිමි නාමලේඛන උපුටනයක්.",
                "description_ta": "கடந்த 3 மாதங்களுக்குள் வழங்கப்பட்ட மின்சாரம்/தண்ணீர் பில் அல்லது வாக்காளர் பட்டியல் நகல்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["bill", "address", "account", "electricity", "water", "ceylon", "ceb", "nwsdb", "electoral"],
                "required_fields_json": ["New Residential Address", "Billing Date"],
                "sort_order": 3,
            },
            {
                "code": "NIC_BIRTH_CERT",
                "title_en": "Certified Copy of Birth Certificate",
                "title_si": "උප්පැන්න සහතිකයේ සහතික කළ පිටපත",
                "title_ta": "பிறப்புச் சான்றிதழின் உறுதிப்படுத்தப்பட்ட நகல்",
                "description_en": "Clear copy of your Birth Certificate issued by the Registrar General's Department.",
                "description_si": "රෙජිස්ට්‍රාර් ජනරාල් දෙපාර්තමේන්තුව මගින් නිකුත් කළ උප්පැන්න සහතිකය.",
                "description_ta": "பதிவாளர் நாயகம் திணைக்களத்தால் வழங்கப்பட்ட பிறப்புச் சான்றிதழ்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["birth", "certificate", "registrar", "date", "district"],
                "required_fields_json": ["Full Name", "Date of Birth", "Registration Number"],
                "sort_order": 4,
            },
            {
                "code": "NIC_RENT_AGREEMENT",
                "title_en": "Tenancy / Lease Agreement & Landlord Consent",
                "title_si": "කුලී / බදු ගිවිසුම සහ හිමිකරුගේ අනුමැතිය",
                "title_ta": "வாடகை ஒப்பந்தம் மற்றும் உரிமையாளர் சம்மதம்",
                "description_en": "Required for rented properties: signed rental agreement plus landlord consent letter.",
                "description_si": "කුලී නිවසක පදිංචි නම් කුලී ගිවිසුම සහ නිවෙස් හිමියාගේ කැමැත්ත ලිපිය.",
                "description_ta": "வாடகை வீட்டிற்கான கையொப்பமிட்ட ஒப்பந்தம் மற்றும் உரிமையாளர் கடிதம்.",
                "is_mandatory": False,
                "condition_key": "residence_type",
                "condition_value": "rented",
                "expected_keywords_json": ["lease", "rent", "tenancy", "agreement", "landlord", "address"],
                "required_fields_json": ["Tenant Name", "Property Address", "Agreement Dates"],
                "sort_order": 5,
            },
            {
                "code": "NIC_MARRIAGE_CERT",
                "title_en": "Marriage Certificate (Address Change After Marriage)",
                "title_si": "විවාහ සහතිකය",
                "title_ta": "திருமணச் சான்றிதழ்",
                "description_en": "Required if updating residential address following marriage.",
                "description_si": "විවාහයෙන් පසු ලිපිනය වෙනස් කරන්නේ නම් විවාහ සහතිකයේ පිටපතක්.",
                "description_ta": "திருமணத்திற்குப் பின் முகவரி மாற்றத்திற்கு திருமணச் சான்றிதழ்.",
                "is_mandatory": False,
                "condition_key": "residence_type",
                "condition_value": "spouse",
                "expected_keywords_json": ["marriage", "certificate", "spouse", "registrar"],
                "required_fields_json": ["Spouse Names", "Marriage Date", "Registration Number"],
                "sort_order": 6,
            },
            {
                "code": "NIC_POLICE_REPORT",
                "title_en": "Police Complaint Extract (Lost NIC)",
                "title_si": "පොලිස් පැමිණිලි පිටපත (නැතිවූ හැඳුනුම්පත සඳහා)",
                "title_ta": "காவல்துறை புகார் நகல் (தொலைந்த அட்டைக்கு)",
                "description_en": "Required when your existing NIC has been lost or stolen.",
                "description_si": "ඔබගේ පැරණි ජාතික හැඳුනුම්පත නැතිවී ඇත්නම් පොලිස් පැමිණිලි උපුටනය.",
                "description_ta": "அடையாள அட்டை தொலைந்திருந்தால் காவல்துறை புகார் சான்றிதழ்.",
                "is_mandatory": False,
                "condition_key": "has_existing_nic",
                "condition_value": "lost",
                "expected_keywords_json": ["police", "complaint", "lost", "nic", "station"],
                "required_fields_json": ["Police Station", "Complaint Reference", "Date"],
                "sort_order": 7,
            },
        ],
    },
    {
        "slug": "birth-certificate-request",
        "code": "BRC",
        "name_en": "Birth Certificate Request",
        "name_si": "උප්පැන්න සහතික පිටපත් ඉල්ලුම් කිරීම",
        "name_ta": "பிறப்புச் சான்றிதழ் விண்ணப்பம்",
        "category": "Civil Registration",
        "description_en": (
            "Illustrative preparation guide for requesting a certified copy or translation of a Sri Lankan "
            "Birth Certificate. Gather registration details, parent identity information, and supporting documents."
        ),
        "description_si": (
            "ශ්‍රී ලංකා උප්පැන්න සහතිකයක සහතික කළ පිටපතක් හෝ පරිවර්තනයක් ලබා ගැනීම සඳහා පූර්ව සූදානම් මාර්ගෝපදේශය."
        ),
        "description_ta": (
            "இலங்கை பிறப்புச் சான்றிதழின் உறுதிப்படுத்தப்பட்ட நகல் அல்லது மொழிபெயர்ப்பைப் பெறுவதற்கான தயாரிப்பு வழிகாட்டி."
        ),
        "preparation_steps_json": [
            "Confirm the birth registration district, Divisional Secretariat division, and birth year.",
            "Locate the birth registration entry number if available (speeds up record search).",
            "Prepare applicant's valid NIC or Passport copy.",
            "Complete the illustrative Birth Certificate Copy Request Form (B63/B63A).",
            "Prepare authorization letter if applying on behalf of another adult."
        ],
        "estimated_duration_mins": 12,
        "official_source_hint": "Verify official requirements with the Registrar General's Department (rgd.gov.lk) or the relevant Divisional Secretariat.",
        "readiness_threshold_pct": 65,
        "icon_name": "child_care",
        "questions": [
            {
                "question_key": "applicant_relation",
                "question_en": "Who are you requesting this birth certificate for?",
                "question_si": "ඔබ මෙම උප්පැන්න සහතිකය ඉල්ලුම් කරන්නේ කවුරුන් සඳහාද?",
                "question_ta": "இந்த பிறப்புச் சான்றிதழை யாருக்காக விண்ணப்பிக்கிறீர்கள்?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "self", "label_en": "Myself", "label_si": "මා සඳහා", "label_ta": "எனக்காக"},
                    {"value": "child", "label_en": "My Child (Minor)", "label_si": "මගේ දරුවා සඳහා", "label_ta": "எனது குழந்தைக்காக"},
                    {"value": "relative", "label_en": "Another Adult / Relative", "label_si": "වෙනත් වැඩිහිටියෙකු සඳහා", "label_ta": "மற்றொரு பெரியவருக்காக"}
                ],
                "help_text_en": "Applying for another adult requires an authorization letter.",
                "sort_order": 1,
            },
            {
                "question_key": "has_old_copy",
                "question_en": "Do you have an old photocopy or the registration entry number?",
                "question_si": "ඔබ සතුව පැරණි පිටපතක් හෝ ලියාපදිංචි අංකය තිබේද?",
                "question_ta": "பழைய நகல் அல்லது பதிவு எண் உங்களிடம் உள்ளதா?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "yes", "label_en": "Yes, I have an old copy / entry number", "label_si": "ඔව්, පැරණි පිටපතක් තිබේ", "label_ta": "ஆம், பழைய நகல் உள்ளது"},
                    {"value": "no", "label_en": "No, I need a search by birth details", "label_si": "නැත, උපන් තොරතුරු අනුව සෙවිය යුතුයි", "label_ta": "இல்லை, பிறப்பு விவரங்கள் மூலம் தேட வேண்டும்"}
                ],
                "help_text_en": "If no old copy exists, additional birth detail verification is prepared.",
                "sort_order": 2,
            },
        ],
        "requirements": [
            {
                "code": "BRC_APPLICANT_NIC",
                "title_en": "Applicant's Valid NIC or Passport Copy",
                "title_si": "ඉල්ලුම්කරුගේ වලංගු හැඳුනුම්පත හෝ විදේශ ගමන් බලපත්‍රය",
                "title_ta": "விண்ணப்பதாரரின் செல்லுபடியாகும் NIC அல்லது கடவுச்சீட்டு",
                "description_en": "Government-issued photo ID of the person submitting the request.",
                "description_si": "ඉල්ලුම්පත ඉදිරිපත් කරන පුද්ගලයාගේ වලංගු හැඳුනුම්පත.",
                "description_ta": "விண்ணப்பிக்கும் நபரின் செல்லுபடியாகும் அடையாள அட்டை.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["nic", "identity", "passport", "name", "sri lanka"],
                "required_fields_json": ["Applicant Full Name", "NIC/Passport Number"],
                "sort_order": 1,
            },
            {
                "code": "BRC_REQUEST_FORM",
                "title_en": "Completed Birth Certificate Request Form",
                "title_si": "සම්පූර්ණ කළ උප්පැන්න සහතික ඉල්ලුම්පත",
                "title_ta": "பூர்த்தி செய்யப்பட்ட பிறப்புச் சான்றிதழ் விண்ணப்பப் படிவம்",
                "description_en": "Filled illustrative request form with full name at birth, date of birth, place of birth, and parents' names.",
                "description_si": "උපන් දිනය, ස්ථානය සහ දෙමාපියන්ගේ නම් ඇතුළත් සම්පූර්ණ කළ ඉල්ලුම්පත.",
                "description_ta": "பிறந்த தேதி, இடம் மற்றும் பெற்றோர் பெயர்களுடன் பூர்த்தி செய்யப்பட்ட படிவம்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["birth", "application", "date", "father", "mother", "district", "name"],
                "required_fields_json": ["Full Name", "Date of Birth", "District", "Parents' Names"],
                "sort_order": 2,
            },
            {
                "code": "BRC_OLD_COPY",
                "title_en": "Previous Birth Certificate Copy / Entry Number Reference",
                "title_si": "පැරණි උප්පැන්න පිටපත හෝ ලියාපදිංචි අංක සටහන",
                "title_ta": "பழைய பிறப்புச் சான்றிதழ் நகல் / பதிவு எண் குறிப்பு",
                "description_en": "Helps locate the civil registration ledger entry quickly.",
                "description_si": "ලියාපදිංචි අංකය පහසුවෙන් සොයා ගැනීමට උපකාරී වේ.",
                "description_ta": "பதிவு எண்ணை விரைவாகக் கண்டறிய உதவுகிறது.",
                "is_mandatory": False,
                "condition_key": "has_old_copy",
                "condition_value": "yes",
                "expected_keywords_json": ["birth", "entry", "registration", "registrar", "division"],
                "required_fields_json": ["Registration Entry Number", "Division"],
                "sort_order": 3,
            },
            {
                "code": "BRC_AUTH_LETTER",
                "title_en": "Signed Authorization Letter & Subject's ID Copy",
                "title_si": "අත්සන් කළ බලය පැවරීමේ ලිපිය",
                "title_ta": "கையொப்பமிட்ட அங்கீகாரக் கடிதம்",
                "description_en": "Required when requesting a birth certificate on behalf of another adult.",
                "description_si": "වෙනත් වැඩිහිටියෙකු වෙනුවෙන් ඉල්ලුම් කරන විට අවශ්‍ය වේ.",
                "description_ta": "மற்றொரு பெரியவருக்காக விண்ணப்பிக்கும்போது தேவைப்படும்.",
                "is_mandatory": False,
                "condition_key": "applicant_relation",
                "condition_value": "relative",
                "expected_keywords_json": ["authorize", "authorization", "behalf", "consent", "nic", "signature"],
                "required_fields_json": ["Authorizer Name", "Authorized Person Name", "Signature"],
                "sort_order": 4,
            },
            {
                "code": "BRC_PARENT_MARRIAGE",
                "title_en": "Parents' Marriage Certificate / Hospital Birth Slip",
                "title_si": "දෙමාපියන්ගේ විවාහ සහතිකය / රෝහල් උපත් සටහන",
                "title_ta": "பெற்றோரின் திருமணச் சான்றிதழ் / மருத்துவமனை பிறப்புச் சீட்டு",
                "description_en": "Helpful supporting evidence for minor child birth certificate requests.",
                "description_si": "කුඩා දරුවෙකුගේ උප්පැන්න පිටපත් සඳහා සහායක ලියවිල්ලකි.",
                "description_ta": "சிறுவர்களுக்கான பிறப்புச் சான்றிதழ் விண்ணப்பத்திற்கு உதவும் ஆவணம்.",
                "is_mandatory": False,
                "condition_key": "applicant_relation",
                "condition_value": "child",
                "expected_keywords_json": ["marriage", "hospital", "birth", "parents", "certificate"],
                "required_fields_json": ["Parents' Names", "Date"],
                "sort_order": 5,
            },
        ],
    },
    {
        "slug": "passport-application",
        "code": "PAS",
        "name_en": "Passport Application",
        "name_si": "විදේශ ගමන් බලපත්‍ර අයදුම්පත",
        "name_ta": "கடவுச்சீட்டு விண்ணப்பம்",
        "category": "Travel & Immigration",
        "description_en": (
            "Illustrative preparation checklist for a Sri Lankan All-Countries Passport (new issue or renewal). "
            "Verify your NIC, original Birth Certificate, digital photo acknowledgement, and supporting credentials."
        ),
        "description_si": (
            "ශ්‍රී ලංකා විදේශ ගමන් බලපත්‍රයක් (නව හෝ අලුත් කිරීම) සඳහා අවශ්‍ය ලියකියවිලි පූර්ව පරීක්ෂාව සහ සූදානම් කිරීම."
        ),
        "description_ta": (
            "இலங்கை கடவுச்சீட்டு (புதியது அல்லது புதுப்பித்தல்) விண்ணப்பத்திற்கான ஆவணத் தயாரிப்பு வழிகாட்டி."
        ),
        "preparation_steps_json": [
            "Complete the illustrative Passport Application Form (Form K-35A) accurately with matching NIC & Birth Certificate names.",
            "Obtain a studio digital photograph acknowledgement slip from an authorized studio.",
            "Verify your original Birth Certificate and valid Sri Lankan NIC are clean and legible.",
            "If renewing, bring your previous passport; if changing name after marriage, bring your Marriage Certificate.",
            "Confirm whether you are preparing for Normal or One-Day processing."
        ],
        "estimated_duration_mins": 20,
        "official_source_hint": "Verify official requirements and current fees with the Department of Immigration and Emigration (immigration.gov.lk).",
        "readiness_threshold_pct": 70,
        "icon_name": "flight_takeoff",
        "questions": [
            {
                "question_key": "passport_type",
                "question_en": "Is this a first-time passport application or a renewal?",
                "question_si": "මෙය පළමු වරට විදේශ ගමන් බලපත්‍ර අයදුම් කිරීමක්ද නැතහොත් අලුත් කිරීමක්ද?",
                "question_ta": "இது முதல் முறை கடவுச்சீட்டு விண்ணப்பமா அல்லது புதுப்பித்தலா?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "new", "label_en": "First-Time Application", "label_si": "පළමු වරට අයදුම් කිරීම", "label_ta": "முதல் முறை விண்ணப்பம்"},
                    {"value": "renewal", "label_en": "Renewal of Existing Passport", "label_si": "පවතින බලපත්‍රය අලුත් කිරීම", "label_ta": "தற்போதைய கடவுச்சீட்டை புதுப்பித்தல்"}
                ],
                "help_text_en": "Renewals require presenting the previous passport.",
                "sort_order": 1,
            },
            {
                "question_key": "profession_endorsement",
                "question_en": "Do you wish to include a professional qualification/occupation in your passport?",
                "question_si": "ඔබගේ වෘත්තිය විදේශ ගමන් බලපත්‍රයේ සඳහන් කිරීමට අවශ්‍යද?",
                "question_ta": "உங்கள் தொழிலை கடவுச்சீட்டில் சேர்க்க விரும்புகிறீர்களா?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "no", "label_en": "No", "label_si": "නැත", "label_ta": "இல்லை"},
                    {"value": "yes", "label_en": "Yes, include my profession", "label_si": "ඔව්, වෘත්තිය ඇතුළත් කරන්න", "label_ta": "ஆம், தொழிலைச் சேர்க்கவும்"}
                ],
                "help_text_en": "Including a profession requires an employment letter or degree/professional certificate.",
                "sort_order": 2,
            },
            {
                "question_key": "name_change_marriage",
                "question_en": "Are you updating your surname after marriage?",
                "question_si": "විවාහයෙන් පසු වාසගම වෙනස් කිරීමට අවශ්‍යද?",
                "question_ta": "திருமணத்திற்குப் பின் குடும்பப் பெயரை மாற்றுகிறீர்களா?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "no", "label_en": "No", "label_si": "නැත", "label_ta": "இல்லை"},
                    {"value": "yes", "label_en": "Yes", "label_si": "ඔව්", "label_ta": "ஆம்"}
                ],
                "help_text_en": "Requires original Marriage Certificate.",
                "sort_order": 3,
            },
        ],
        "requirements": [
            {
                "code": "PAS_NIC",
                "title_en": "Valid Sri Lankan National Identity Card (NIC)",
                "title_si": "වලංගු ශ්‍රී ලංකා ජාතික හැඳුනුම්පත",
                "title_ta": "செல்லுபடியாகும் இலங்கை தேசிய அடையாள அட்டை",
                "description_en": "Original NIC and clear front/back photocopy with matching personal details.",
                "description_si": "මුල් ජාතික හැඳුනුම්පත සහ දෙපැත්තේ පැහැදිලි පිටපතක්.",
                "description_ta": "அசல் NIC மற்றும் தெளிவான இருபுற நகல்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["nic", "identity", "national", "sri lanka", "name"],
                "required_fields_json": ["Full Name", "NIC Number", "Date of Birth"],
                "sort_order": 1,
            },
            {
                "code": "PAS_BIRTH_CERT",
                "title_en": "Original Birth Certificate",
                "title_si": "මුල් උප්පැන්න සහතිකය",
                "title_ta": "அசல் பிறப்புச் சான்றிதழ்",
                "description_en": "Original certified Sri Lankan Birth Certificate (clear scan for readiness check).",
                "description_si": "මුල් සහතික කළ උප්පැන්න සහතිකය.",
                "description_ta": "உறுதிப்படுத்தப்பட்ட அசல் பிறப்புச் சான்றிதழ்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["birth", "certificate", "registrar", "date", "district"],
                "required_fields_json": ["Full Name", "Date of Birth", "Registration Number"],
                "sort_order": 2,
            },
            {
                "code": "PAS_PHOTO_SLIP",
                "title_en": "Digital Studio Photograph Acknowledgement Slip",
                "title_si": "ඩිජිටල් ඡායාරූප කුවිතාන්සිය",
                "title_ta": "டிஜிட்டல் புகைப்பட ரசீது",
                "description_en": "Photo studio acknowledgement slip with photo reference barcode/number.",
                "description_si": "බලයලත් ඡායාරූප ශාලාවකින් ලබාගත් ඡායාරූප කුවිතාන්සිය.",
                "description_ta": "அங்கீகரிக்கப்பட்ட ஸ்டுடியோவின் புகைப்பட ரசீது.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["photo", "studio", "acknowledgement", "passport", "reference", "receipt"],
                "required_fields_json": ["Photo Reference Number", "Studio Name", "Date"],
                "sort_order": 3,
            },
            {
                "code": "PAS_APP_FORM",
                "title_en": "Completed Passport Application Form (K-35A)",
                "title_si": "සම්පූර්ණ කළ විදේශ ගමන් බලපත්‍ර අයදුම්පත (K-35A)",
                "title_ta": "பூர்த்தி செய்யப்பட்ட கடவுச்சீட்டு விண்ணப்பப் படிவம் (K-35A)",
                "description_en": "Completed illustrative K-35A application form with personal, address, and contact details.",
                "description_si": "සම්පූර්ණ කළ K-35A අයදුම්පත.",
                "description_ta": "பூர்த்தி செய்யப்பட்ட K-35A விண்ணப்பப் படிவம்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["passport", "application", "k-35", "k35", "name", "address", "nic"],
                "required_fields_json": ["Applicant Name", "NIC Number", "Permanent Address", "Signature"],
                "sort_order": 4,
            },
            {
                "code": "PAS_OLD_PASSPORT",
                "title_en": "Previous Passport Bio-Data Page",
                "title_si": "පැරණි විදේශ ගමන් බලපත්‍රය",
                "title_ta": "பழைய கடவுச்சீட்டு தகவல் பக்கம்",
                "description_en": "Required for renewals: previous Sri Lankan passport bio-data page.",
                "description_si": "අලුත් කිරීම සඳහා පැරණි ගමන් බලපත්‍රය.",
                "description_ta": "புதுப்பித்தலுக்கு பழைய கடவுச்சீட்டு தேவை.",
                "is_mandatory": False,
                "condition_key": "passport_type",
                "condition_value": "renewal",
                "expected_keywords_json": ["passport", "sri lanka", "expiry", "number", "nationality"],
                "required_fields_json": ["Previous Passport Number", "Expiry Date"],
                "sort_order": 5,
            },
            {
                "code": "PAS_PROFESSION_PROOF",
                "title_en": "Professional Qualification / Employment Confirmation",
                "title_si": "වෘත්තීය සුදුසුකම් / රැකියා තහවුරු කිරීමේ ලිපිය",
                "title_ta": "தொழில் தகுதி / வேலை உறுதிப்படுத்தல் கடிதம்",
                "description_en": "Degree certificate, professional membership, or official employer confirmation letter.",
                "description_si": "උපාධි සහතිකය හෝ සේවායෝජක තහවුරු කිරීමේ ලිපිය.",
                "description_ta": "பட்டச் சான்றிதழ் அல்லது நிறுவன உறுதிப்படுத்தல் கடிதம்.",
                "is_mandatory": False,
                "condition_key": "profession_endorsement",
                "condition_value": "yes",
                "expected_keywords_json": ["degree", "employment", "profession", "engineer", "doctor", "manager", "certified", "employer"],
                "required_fields_json": ["Holder Name", "Occupation/Qualification", "Issuing Authority"],
                "sort_order": 6,
            },
            {
                "code": "PAS_MARRIAGE_CERT",
                "title_en": "Marriage Certificate (Surname Update)",
                "title_si": "විවාහ සහතිකය (වාසගම වෙනස් කිරීම සඳහා)",
                "title_ta": "திருமணச் சான்றிதழ் (குடும்பப் பெயர் மாற்றத்திற்கு)",
                "description_en": "Original Marriage Certificate if requesting surname endorsement.",
                "description_si": "වාසගම ඇතුළත් කිරීම සඳහා මුල් විවාහ සහතිකය.",
                "description_ta": "குடும்பப் பெயர் சேர்ப்பதற்கு அசல் திருமணச் சான்றிதழ்.",
                "is_mandatory": False,
                "condition_key": "name_change_marriage",
                "condition_value": "yes",
                "expected_keywords_json": ["marriage", "certificate", "registrar", "spouse"],
                "required_fields_json": ["Spouse Names", "Marriage Date"],
                "sort_order": 7,
            },
        ],
    },
    {
        "slug": "driving-licence-renewal",
        "code": "DLR",
        "name_en": "Driving Licence Renewal",
        "name_si": "රියදුරු බලපත්‍රය අලුත් කිරීම",
        "name_ta": "ஓட்டுநர் உரிமம் புதுப்பித்தல்",
        "category": "Transport & Licensing",
        "description_en": (
            "Illustrative preparation guide for renewing a Sri Lankan Driving Licence (light or heavy vehicle). "
            "Check medical fitness certificate readiness, current licence details, and NIC requirements."
        ),
        "description_si": (
            "ශ්‍රී ලංකා රියදුරු බලපත්‍රය අලුත් කිරීම සඳහා වෛද්‍ය සහතිකය, හැඳුනුම්පත සහ පැරණි බලපත්‍රය සූදානම් කිරීමේ මාර්ගෝපදේශය."
        ),
        "description_ta": (
            "இலங்கை ஓட்டுநர் உரிமத்தைப் புதுப்பிப்பதற்கான மருத்துவச் சான்றிதழ் மற்றும் ஆவணத் தயாரிப்பு வழிகாட்டி."
        ),
        "preparation_steps_json": [
            "Obtain a valid Medical Fitness Certificate from the National Transport Medical Institute (NTMI).",
            "Check your existing driving licence vehicle classes and expiry date.",
            "Keep your original valid NIC ready (and proof of address if your address changed).",
            "Confirm whether your renewal involves heavy vehicle classes (which have shorter medical validity periods)."
        ],
        "estimated_duration_mins": 16,
        "official_source_hint": "Verify official renewal requirements with the Department of Motor Traffic (dmt.gov.lk) and NTMI (ntmi.lk).",
        "readiness_threshold_pct": 65,
        "icon_name": "directions_car",
        "questions": [
            {
                "question_key": "vehicle_class",
                "question_en": "Which vehicle class are you renewing?",
                "question_si": "ඔබ අලුත් කරන්නේ කුමන වාහන පන්තියේ බලපත්‍රයද?",
                "question_ta": "எந்த வாகன வகுப்பு உரிமத்தைப் புதுப்பிக்கிறீர்கள்?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "light", "label_en": "Light Vehicles (Motor Car / Motorcycle / Three-Wheeler)", "label_si": "සැහැල්ලු වාහන", "label_ta": "இலகுரக வாகனங்கள்"},
                    {"value": "heavy", "label_en": "Heavy Vehicles (Bus / Lorry / Dual Purpose Commercial)", "label_si": "බර වාහන", "label_ta": "கனரக வாகனங்கள்"}
                ],
                "help_text_en": "Heavy vehicle renewals strictly require an up-to-date NTMI medical fitness report.",
                "sort_order": 1,
            },
            {
                "question_key": "address_changed",
                "question_en": "Has your residential address changed since your last licence was issued?",
                "question_si": "පෙර බලපත්‍රය ලබාගත් පසු ඔබගේ ලිපිනය වෙනස් වී තිබේද?",
                "question_ta": "முந்தைய உரிமத்திற்குப் பிறகு உங்கள் முகவரி மாறியுள்ளதா?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "no", "label_en": "No, same address", "label_si": "නැත, එම ලිපිනයමයි", "label_ta": "இல்லை, அதே முகவரி"},
                    {"value": "yes", "label_en": "Yes, I moved to a new address", "label_si": "ඔව්, ලිපිනය වෙනස් වී ඇත", "label_ta": "ஆம், முகவரி மாறியுள்ளது"}
                ],
                "help_text_en": "Address changes require a Grama Niladhari certificate or utility bill.",
                "sort_order": 2,
            },
        ],
        "requirements": [
            {
                "code": "DLR_EXISTING_LICENCE",
                "title_en": "Current Driving Licence",
                "title_si": "දැනට පවතින රියදුරු බලපත්‍රය",
                "title_ta": "தற்போதைய ஓட்டுநர் உரிமம்",
                "description_en": "Existing Sri Lankan Driving Licence showing licence number, classes, and expiry date.",
                "description_si": "දැනට පවතින ශ්‍රී ලංකා රියදුරු බලපත්‍රය.",
                "description_ta": "உரிம எண் மற்றும் காலாவதி தேதியுடன் கூடிய தற்போதைய உரிமம்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["driving", "licence", "license", "motor", "traffic", "class", "expiry"],
                "required_fields_json": ["Licence Number", "Full Name", "Vehicle Classes", "Expiry Date"],
                "sort_order": 1,
            },
            {
                "code": "DLR_NIC",
                "title_en": "Valid National Identity Card (NIC)",
                "title_si": "වලංගු ජාතික හැඳුනුම්පත",
                "title_ta": "செல்லுபடியாகும் தேசிய அடையாள அட்டை",
                "description_en": "Original valid Sri Lankan NIC matching the licence holder's details.",
                "description_si": "බලපත්‍ර හිමියාගේ වලංගු ජාතික හැඳුනුම්පත.",
                "description_ta": "உரிமதாரரின் செல்லுபடியாகும் NIC.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["nic", "identity", "national", "sri lanka", "name"],
                "required_fields_json": ["Full Name", "NIC Number"],
                "sort_order": 2,
            },
            {
                "code": "DLR_MEDICAL_CERT",
                "title_en": "NTMI Medical Fitness Certificate",
                "title_si": "ජාතික ප්‍රවාහන වෛද්‍ය ආයතන (NTMI) වෛද්‍ය සහතිකය",
                "title_ta": "NTMI மருத்துவ தகுதிச் சான்றிதழ்",
                "description_en": "Valid medical fitness report issued within the last 6 months by NTMI.",
                "description_si": "මාස 6ක් ඇතුළත නිකුත් කළ NTMI වෛද්‍ය යෝග්‍යතා සහතිකය.",
                "description_ta": "கடந்த 6 மாதங்களுக்குள் வழங்கப்பட்ட NTMI மருத்துவச் சான்றிதழ்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["medical", "ntmi", "fitness", "transport", "doctor", "vision", "fit"],
                "required_fields_json": ["Applicant Name", "Medical Result", "Issue Date", "Doctor/NTMI Stamp"],
                "sort_order": 3,
            },
            {
                "code": "DLR_ADDRESS_PROOF",
                "title_en": "Grama Niladhari Certificate / Address Proof",
                "title_si": "ලිපිනය තහවුරු කරන ග්‍රාම නිලධාරී සහතිකය",
                "title_ta": "முகவரி ஆதாரம் / கிராம அலுவலர் சான்றிதழ்",
                "description_en": "Required if your residential address differs from your NIC or existing licence.",
                "description_si": "ලිපිනය වෙනස් වී ඇත්නම් ග්‍රාම නිලධාරී සහතිකය හෝ බිල්පත.",
                "description_ta": "முகவரி மாறியிருந்தால் கிராம அலுவலர் சான்றிதழ் அல்லது பில்.",
                "is_mandatory": False,
                "condition_key": "address_changed",
                "condition_value": "yes",
                "expected_keywords_json": ["grama", "niladhari", "address", "residence", "bill"],
                "required_fields_json": ["New Address", "Verification Date"],
                "sort_order": 4,
            },
        ],
    },
    {
        "slug": "certified-document-request",
        "code": "CDR",
        "name_en": "Certified Document Request",
        "name_si": "සහතික කළ ලේඛන ඉල්ලුම් කිරීම",
        "name_ta": "உறுதிப்படுத்தப்பட்ட ஆவண விண்ணப்பம்",
        "category": "Administrative & Certification",
        "description_en": (
            "Illustrative preparation workflow for requesting true-copy certification or attestation of personal "
            "documents (character/residence certificates, educational copies, or affidavits) at local offices."
        ),
        "description_si": (
            "පුද්ගලික ලියකියවිලි සත්‍ය පිටපත් ලෙස සහතික කර ගැනීම හෝ ප්‍රාදේශීය ලේකම් කාර්යාල සහතික ලබා ගැනීමේ සූදානම් මාර්ගෝපදේශය."
        ),
        "description_ta": (
            "தனிப்பட்ட ஆவணங்களின் உண்மை நகல் சான்றிதழ் அல்லது அத்தாட்சி பெறுவதற்கான தயாரிப்பு வழிகாட்டி."
        ),
        "preparation_steps_json": [
            "Bring BOTH the original document and clean photocopies to be certified.",
            "Prepare your valid Sri Lankan NIC for identity confirmation.",
            "Draft a brief request letter stating the purpose of certification (employment, education, banking, or travel).",
            "If requesting an income or residence attestation, obtain preliminary Grama Niladhari verification first."
        ],
        "estimated_duration_mins": 10,
        "official_source_hint": "Verify official attestation rules with your Divisional Secretariat, Justice of the Peace, or Ministry of Foreign Affairs (mfa.gov.lk) for consular attestation.",
        "readiness_threshold_pct": 65,
        "icon_name": "verified",
        "questions": [
            {
                "question_key": "certification_purpose",
                "question_en": "What is the primary purpose of your certified document request?",
                "question_si": "සහතික කළ ලේඛනය අවශ්‍ය වන ප්‍රධාන කාරණය කුමක්ද?",
                "question_ta": "உறுதிப்படுத்தப்பட்ட ஆவணத்தின் முக்கிய நோக்கம் என்ன?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "local", "label_en": "Local Use (Banking, Employment, Education)", "label_si": "දේශීය භාවිතය", "label_ta": "உள்ளூர் பயன்பாடு"},
                    {"value": "overseas", "label_en": "Overseas / Consular Use", "label_si": "විදේශීය භාවිතය", "label_ta": "வெளிநாட்டு பயன்பாடு"}
                ],
                "help_text_en": "Overseas use often requires an official English translation as well.",
                "sort_order": 1,
            },
            {
                "question_key": "needs_gn_letter",
                "question_en": "Does this request involve residential or character verification?",
                "question_si": "මෙයට පදිංචිය හෝ චරිත සහතිකයක් ඇතුළත් වේද?",
                "question_ta": "இதில் வசிப்பிட அல்லது நன்னடத்தை சரிபார்ப்பு உள்ளதா?",
                "input_type": "single_choice",
                "options_json": [
                    {"value": "no", "label_en": "No, true-copy certification only", "label_si": "නැත, සත්‍ය පිටපත් සහතිකය පමණි", "label_ta": "இல்லை, உண்மை நகல் சான்றிதழ் மட்டும்"},
                    {"value": "yes", "label_en": "Yes, includes residence/character attestation", "label_si": "ඔව්, පදිංචි/චරිත සහතිකය ඇතුළත්", "label_ta": "ஆம், வசிப்பிட/நன்னடத்தை சான்றிதழ் உள்ளது"}
                ],
                "help_text_en": "Adds Grama Niladhari preliminary report to your checklist.",
                "sort_order": 2,
            },
        ],
        "requirements": [
            {
                "code": "CDR_NIC",
                "title_en": "Applicant's Valid National Identity Card (NIC)",
                "title_si": "ඉල්ලුම්කරුගේ වලංගු ජාතික හැඳුනුම්පත",
                "title_ta": "விண்ணப்பதாரரின் செல்லுபடியாகும் NIC",
                "description_en": "Original NIC and photocopy for applicant identity verification.",
                "description_si": "ඉල්ලුම්කරුගේ අනන්‍යතාවය තහවුරු කිරීම සඳහා ජාතික හැඳුනුම්පත.",
                "description_ta": "விண்ணப்பதாரரின் அடையாளத்தை உறுதிப்படுத்த NIC.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["nic", "identity", "national", "sri lanka", "name"],
                "required_fields_json": ["Full Name", "NIC Number"],
                "sort_order": 1,
            },
            {
                "code": "CDR_ORIGINAL_DOC",
                "title_en": "Original Source Document to Be Certified",
                "title_si": "සහතික කර ගත යුතු මුල් ලේඛනය",
                "title_ta": "சான்றளிக்கப்பட வேண்டிய அசல் ஆவணம்",
                "description_en": "Clear scan/copy of the original document (certificate, deed, transcript, or record) for preliminary readability check.",
                "description_si": "සහතික කිරීමට අවශ්‍ය මුල් ලේඛනයේ පැහැදිලි පිටපතක්.",
                "description_ta": "சான்றளிக்கப்பட வேண்டிய அசல் ஆவணத்தின் தெளிவான நகல்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["certificate", "document", "name", "date", "issued", "signature", "registrar", "authority"],
                "required_fields_json": ["Document Title", "Holder Name", "Issue Date"],
                "sort_order": 2,
            },
            {
                "code": "CDR_REQUEST_LETTER",
                "title_en": "Signed Certification Request Letter",
                "title_si": "අත්සන් කළ සහතික කිරීමේ ඉල්ලීම් ලිපිය",
                "title_ta": "கையொப்பமிட்ட சான்றிதழ் கோரிக்கைக் கடிதம்",
                "description_en": "Short signed letter specifying the document(s) to certify and intended purpose.",
                "description_si": "සහතික කිරීමේ අරමුණ සඳහන් කර අත්සන් කළ ලිපිය.",
                "description_ta": "சான்றளிப்பின் நோக்கத்தைக் குறிப்பிடும் கையொப்பமிட்ட கடிதம்.",
                "is_mandatory": True,
                "condition_key": None,
                "condition_value": None,
                "expected_keywords_json": ["request", "certify", "certified", "purpose", "signature", "date"],
                "required_fields_json": ["Applicant Name", "Purpose", "Signature"],
                "sort_order": 3,
            },
            {
                "code": "CDR_SWORN_TRANSLATION",
                "title_en": "Sworn English Translation (Overseas Use)",
                "title_si": "දිවුරුම් දුන් ඉංග්‍රීසි පරිවර්තනය",
                "title_ta": "சத்தியப்பிரமாண ஆங்கில மொழிபெயர்ப்பு",
                "description_en": "Required if presenting Sinhala or Tamil documents for overseas/consular attestation.",
                "description_si": "විදේශ භාවිතය සඳහා සිංහල/දෙමළ ලේඛනවල නිල ඉංග්‍රීසි පරිවර්තනය.",
                "description_ta": "வெளிநாட்டு பயன்பாட்டிற்கான அதிகாரப்பூர்வ ஆங்கில மொழிபெயர்ப்பு.",
                "is_mandatory": False,
                "condition_key": "certification_purpose",
                "condition_value": "overseas",
                "expected_keywords_json": ["translation", "sworn", "translator", "certified", "true"],
                "required_fields_json": ["Translator Name", "Certification Stamp", "Date"],
                "sort_order": 4,
            },
            {
                "code": "CDR_GN_REPORT",
                "title_en": "Grama Niladhari Verification Report",
                "title_si": "ග්‍රාම නිලධාරී වාර්තාව",
                "title_ta": "கிராம அலுவலர் சரிபார்ப்பு அறிக்கை",
                "description_en": "Preliminary Grama Niladhari confirmation for residence or character attestation.",
                "description_si": "පදිංචි හෝ චරිත සහතික සඳහා ග්‍රාම නිලධාරී වාර්තාව.",
                "description_ta": "வசிப்பிட அல்லது நன்னடத்தை சான்றிதழுக்கான கிராம அலுவலர் அறிக்கை.",
                "is_mandatory": False,
                "condition_key": "needs_gn_letter",
                "condition_value": "yes",
                "expected_keywords_json": ["grama", "niladhari", "character", "residence", "division"],
                "required_fields_json": ["GN Division", "Applicant Name", "Signature/Stamp"],
                "sort_order": 5,
            },
        ],
    },
]

CENTRES_SEED = [
    {
        "code": "COL-01",
        "name": "Colombo Central Citizen Service Centre (Simulated)",
        "district": "Colombo",
        "province": "Western",
        "address": "No. 42 Civic Square, Colombo 07 (Simulated Demonstration Centre)",
        "phone_simulated": "+94 11 000 1001",
        "operating_hours": "Mon–Fri: 08:30 AM – 04:00 PM",
        "active_counters": 6,
        "supported_service_slugs_json": [
            "nic-address-change",
            "birth-certificate-request",
            "passport-application",
            "driving-licence-renewal",
            "certified-document-request",
        ],
    },
    {
        "code": "KAN-01",
        "name": "Kandy Regional Citizen Service Hub (Simulated)",
        "district": "Kandy",
        "province": "Central",
        "address": "No. 18 Peradeniya Road, Kandy (Simulated Demonstration Centre)",
        "phone_simulated": "+94 81 000 2002",
        "operating_hours": "Mon–Fri: 08:30 AM – 04:00 PM",
        "active_counters": 4,
        "supported_service_slugs_json": [
            "nic-address-change",
            "birth-certificate-request",
            "passport-application",
            "driving-licence-renewal",
            "certified-document-request",
        ],
    },
    {
        "code": "GAL-01",
        "name": "Galle Southern Citizen Service Centre (Simulated)",
        "district": "Galle",
        "province": "Southern",
        "address": "No. 105 Wakwella Road, Galle (Simulated Demonstration Centre)",
        "phone_simulated": "+94 91 000 3003",
        "operating_hours": "Mon–Fri: 08:30 AM – 04:00 PM",
        "active_counters": 4,
        "supported_service_slugs_json": [
            "nic-address-change",
            "birth-certificate-request",
            "driving-licence-renewal",
            "certified-document-request",
        ],
    },
    {
        "code": "JAF-01",
        "name": "Jaffna Northern Citizen Service Centre (Simulated)",
        "district": "Jaffna",
        "province": "Northern",
        "address": "No. 27 Hospital Road, Jaffna (Simulated Demonstration Centre)",
        "phone_simulated": "+94 21 000 4004",
        "operating_hours": "Mon–Fri: 08:30 AM – 04:00 PM",
        "active_counters": 3,
        "supported_service_slugs_json": [
            "nic-address-change",
            "birth-certificate-request",
            "passport-application",
            "certified-document-request",
        ],
    },
    {
        "code": "GAM-01",
        "name": "Gampaha District Citizen Hub (Simulated)",
        "district": "Gampaha",
        "province": "Western",
        "address": "No. 64 Colombo Road, Gampaha (Simulated Demonstration Centre)",
        "phone_simulated": "+94 33 000 5005",
        "operating_hours": "Mon–Fri: 08:30 AM – 04:00 PM",
        "active_counters": 5,
        "supported_service_slugs_json": [
            "nic-address-change",
            "birth-certificate-request",
            "driving-licence-renewal",
            "certified-document-request",
        ],
    },
    {
        "code": "KUR-01",
        "name": "Kurunegala Wayamba Citizen Centre (Simulated)",
        "district": "Kurunegala",
        "province": "North Western",
        "address": "No. 14 Kandy Road, Kurunegala (Simulated Demonstration Centre)",
        "phone_simulated": "+94 37 000 6006",
        "operating_hours": "Mon–Fri: 08:30 AM – 04:00 PM",
        "active_counters": 4,
        "supported_service_slugs_json": [
            "nic-address-change",
            "birth-certificate-request",
            "passport-application",
            "driving-licence-renewal",
            "certified-document-request",
        ],
    },
]

SLOT_WINDOWS = [
    (time(9, 0), time(9, 30)),
    (time(9, 30), time(10, 0)),
    (time(10, 0), time(10, 30)),
    (time(10, 30), time(11, 0)),
    (time(11, 0), time(11, 30)),
    (time(13, 30), time(14, 0)),
    (time(14, 0), time(14, 30)),
    (time(14, 30), time(15, 0)),
    (time(15, 0), time(15, 30)),
]


def seed_database(db: Session) -> None:
    """Idempotently seed services, requirements, questions, centres, and upcoming slots."""
    slug_to_service = {}

    for svc_data in SERVICES_SEED:
        svc = db.query(Service).filter(Service.slug == svc_data["slug"]).first()
        if not svc:
            svc = Service(
                slug=svc_data["slug"],
                code=svc_data["code"],
                name_en=svc_data["name_en"],
                name_si=svc_data["name_si"],
                name_ta=svc_data["name_ta"],
                category=svc_data["category"],
                description_en=svc_data["description_en"],
                description_si=svc_data["description_si"],
                description_ta=svc_data["description_ta"],
                preparation_steps_json=svc_data["preparation_steps_json"],
                estimated_duration_mins=svc_data["estimated_duration_mins"],
                official_source_hint=svc_data["official_source_hint"],
                readiness_threshold_pct=svc_data["readiness_threshold_pct"],
                icon_name=svc_data["icon_name"],
                is_active=True,
            )
            db.add(svc)
            db.flush()

        slug_to_service[svc.slug] = svc

        for q_data in svc_data["questions"]:
            exists_q = (
                db.query(ServiceQuestion)
                .filter(
                    ServiceQuestion.service_id == svc.id,
                    ServiceQuestion.question_key == q_data["question_key"],
                )
                .first()
            )
            if not exists_q:
                db.add(ServiceQuestion(service_id=svc.id, **q_data))

        for r_data in svc_data["requirements"]:
            exists_r = (
                db.query(ServiceRequirement)
                .filter(
                    ServiceRequirement.service_id == svc.id,
                    ServiceRequirement.code == r_data["code"],
                )
                .first()
            )
            if not exists_r:
                db.add(ServiceRequirement(service_id=svc.id, **r_data))

    db.flush()

    centres = []
    for c_data in CENTRES_SEED:
        centre = db.query(ServiceCentre).filter(ServiceCentre.code == c_data["code"]).first()
        if not centre:
            centre = ServiceCentre(**c_data, is_simulated=True)
            db.add(centre)
            db.flush()
        centres.append(centre)

    # Ensure simulated slots exist for today + next 10 days (skip Sundays for realism, keep Saturdays half-day or include today always)
    today = date.today()
    ensure_slots_for_range(db, centres, slug_to_service, today, days=10)
    db.commit()


def ensure_slots_for_range(
    db: Session,
    centres: list,
    slug_to_service: dict,
    start_date: date,
    days: int = 10,
) -> None:
    for offset in range(days):
        slot_dt = start_date + timedelta(days=offset)
        # Keep today always available for demo/testing; skip future Sundays
        if offset > 0 and slot_dt.weekday() == 6:
            continue

        # Check if slots already exist for this date to keep startup fast
        existing_for_date = (
            db.query(AppointmentSlot.id)
            .filter(AppointmentSlot.slot_date == slot_dt)
            .first()
        )
        if existing_for_date:
            continue

        new_slots = []
        for centre in centres:
            for slug in centre.supported_service_slugs_json:
                svc = slug_to_service.get(slug)
                if not svc:
                    continue
                for start_t, end_t in SLOT_WINDOWS:
                    new_slots.append(
                        AppointmentSlot(
                            centre_id=centre.id,
                            service_id=svc.id,
                            slot_date=slot_dt,
                            start_time=start_t,
                            end_time=end_t,
                            capacity=5,
                            booked_count=0,
                            is_available=True,
                        )
                    )
        if new_slots:
            db.bulk_save_objects(new_slots)
