/**
 * FootGuard 360 AI · Patient & Doctor Survey (English + हिन्दी)
 *
 * How to run: script.google.com > New project > paste this whole file >
 * choose createFootGuardSurvey > Run > allow access > View > Logs.
 * Each run creates a NEW form and a NEW response sheet.
 */

// ── Fill these in before running (leave '' to hide the line) ─────────
const TEAM_NAME = '';
const CONTACT = ''; // email or phone for questions
const INSTITUTION = 'SSETC · Symbiosis Hackathon';

// ── Brand words ──────────────────────────────────────────────────────
const BRAND = 'FootGuard 360 AI';
const INSOLE = 'SoleSense';

const YES_MAYBE_NO = ['Yes / हाँ', 'Maybe / शायद', 'No / नहीं'];
const YES_NO = ['Yes / हाँ', 'No / नहीं'];

function createFootGuardSurvey() {
  const form = FormApp.create(BRAND + ' · Foot Health Survey');

  const credits = [
    INSTITUTION,
    TEAM_NAME ? 'Team: ' + TEAM_NAME : '',
    CONTACT ? 'Questions: ' + CONTACT : '',
  ].filter(String).join('\n');

  form.setDescription(
    'CATCH IT BEFORE IT OPENS · घाव बनने से पहले पहचानें\n\n' +
    'Diabetes can slowly take away feeling in the feet, so an injury can grow ' +
    'without any pain. We are building ' + BRAND + ' to notice early warning ' +
    'signs. Your answers will shape it.\n\n' +
    'शुगर से पैरों में महसूस करने की क्षमता धीरे-धीरे कम हो सकती है, और चोट ' +
    'बिना दर्द के बढ़ सकती है। हम ऐसे शुरुआती संकेत पहचानने के लिए ' + BRAND +
    ' बना रहे हैं। आपके जवाब इसे बेहतर बनाएँगे।\n\n' +
    '⏱ About 3–4 minutes · लगभग 3–4 मिनट\n\n' + credits
  );

  form.setCollectEmail(false);
  form.setProgressBar(true);
  form.setShuffleQuestions(false);
  form.setAllowResponseEdits(false);
  form.setShowLinkToRespondAgain(true); // one tablet, many people
  form.setConfirmationMessage(
    'Thank you! Your answer helps us protect more feet. 👣\n' +
    'धन्यवाद! आपका जवाब और पैरों को सुरक्षित रखने में हमारी मदद करेगा।'
  );

  // ═══ PAGE 1 · CONSENT ═════════════════════════════════════════════
  const consent = form.addMultipleChoiceItem()
    .setTitle('Do you agree to take part?\nक्या आप इस सर्वे में भाग लेना चाहते हैं?')
    .setHelpText(
      'Taking part is your choice and you can stop at any time. We do not ' +
      'collect your email, and your name is optional. Answers are used only ' +
      'for this hackathon project.\n\n' +
      'भाग लेना आपकी मर्ज़ी है और आप कभी भी रुक सकते हैं। हम आपका ईमेल नहीं लेते, ' +
      'और नाम बताना ज़रूरी नहीं है। जवाब सिर्फ़ इस प्रोजेक्ट के लिए इस्तेमाल होंगे।'
    )
    .setRequired(true);

  // ═══ PAGE 2 · ROLE ════════════════════════════════════════════════
  const rolePage = form.addPageBreakItem().setTitle('About you / आपके बारे में');

  const role = form.addMultipleChoiceItem()
    .setTitle('Who are you?\nआप कौन हैं?')
    .setRequired(true);

  // ═══ PATIENT · BACKGROUND ═════════════════════════════════════════
  // Asked BEFORE the product is shown, so the answers are not biased.
  const patientPage = form.addPageBreakItem()
    .setTitle('Your health and feet / आपकी सेहत और पैर');

  text(form, 'P1. Name (optional)\nनाम (ज़रूरी नहीं)', false);

  form.addTextItem()
    .setTitle('P2. Age\nउम्र')
    .setValidation(FormApp.createTextValidation()
      .setHelpText('Enter your age in numbers / उम्र अंकों में लिखें')
      .requireNumberBetween(1, 120)
      .build())
    .setRequired(true);

  choice(form, 'P3. Gender\nलिंग',
    ['Male / पुरुष', 'Female / महिला', 'Other / अन्य', 'Prefer not to say / बताना नहीं चाहते'],
    false);

  choice(form, 'P4. How long have you had diabetes (sugar)?\nआपको कितने समय से शुगर है?',
    ['I do not have diabetes / मुझे शुगर नहीं है',
     'Less than 1 year / 1 साल से कम',
     '1–5 years / 1–5 साल',
     '6–10 years / 6–10 साल',
     'More than 10 years / 10 साल से ज़्यादा']);

  checkboxes(form, 'P5. Have you noticed any of these in your feet?\nक्या आपको पैरों में इनमें से कुछ महसूस हुआ है?',
    ['Numbness / सुन्नपन',
     'Tingling or burning / झनझनाहट या जलन',
     'Wounds that heal slowly / घाव देर से भरना',
     'A foot ulcer in the past / पहले कभी पैर में अल्सर',
     'None of these / इनमें से कोई नहीं']);

  choice(form, 'P6. How often do you check your feet?\nआप अपने पैरों की जाँच कितनी बार करते हैं?',
    ['Every day / रोज़',
     'Every week / हर हफ़्ते',
     'Only when something hurts / सिर्फ़ दर्द होने पर',
     'Almost never / लगभग कभी नहीं']);

  choice(form, 'P7. Do you use a smartphone?\nक्या आप स्मार्टफ़ोन इस्तेमाल करते हैं?',
    ['Yes, on my own / हाँ, खुद',
     'Yes, with family help / हाँ, परिवार की मदद से',
     'No / नहीं']);

  // ═══ PATIENT · IDEA + FEEDBACK ════════════════════════════════════
  form.addPageBreakItem().setTitle('Meet ' + INSOLE + ' / मिलिए ' + INSOLE + ' से');

  form.addSectionHeaderItem()
    .setTitle('A doctor will explain first / पहले डॉक्टर समझाएँगे')
    .setHelpText(
      'Before you answer, a doctor will explain diabetic foot problems and show ' +
      'you the foot check.\n\n' +
      'जवाब देने से पहले डॉक्टर आपको शुगर से होने वाली पैरों की समस्याओं और ' +
      'पैरों की जाँच के बारे में बताएँगे।'
    );

  addProductIntro(form);

  choice(form, 'P8. Would you use ' + INSOLE + ' every day?\nक्या आप ' + INSOLE + ' रोज़ इस्तेमाल करेंगे?', YES_MAYBE_NO);

  choice(form, 'P9. Which would you prefer?\nआप क्या पसंद करेंगे?',
    ['A smart insole in my own shoes / अपने जूतों में स्मार्ट इनसोल',
     'New smart shoes / नए स्मार्ट जूते',
     'Neither / दोनों में से कोई नहीं']);

  choice(form, 'P10. Would a warning about a possible foot problem be useful?\nक्या पैर की संभावित समस्या की चेतावनी आपके काम आएगी?', YES_MAYBE_NO);

  checkboxes(form, 'P11. What would you like in the app?\nआप ऐप में क्या चाहेंगे?',
    ['Alerts about my feet / पैरों के अलर्ट',
     'Voice help in my language / अपनी भाषा में आवाज़ से मदद',
     'Sugar and medicine record / शुगर और दवा का रिकॉर्ड',
     'Connect with a doctor / डॉक्टर से संपर्क',
     'Alerts to a family member / परिवार को अलर्ट']);

  choice(form, 'P12. What could you pay for one pair of smart insoles?\nस्मार्ट इनसोल की एक जोड़ी के लिए आप कितना दे सकते हैं?',
    ['Up to ₹2,000 / ₹2,000 तक',
     '₹2,001 – ₹4,000',
     'More than ₹4,000 / ₹4,000 से ज़्यादा',
     'Only if free or given by a clinic / सिर्फ़ मुफ़्त या क्लिनिक से मिलने पर']);

  choice(form, 'P13. What could you pay every month for monitoring by your clinic?\nक्लिनिक से निगरानी के लिए आप हर महीने कितना दे सकते हैं?',
    ['Nothing / कुछ नहीं',
     'Up to ₹149 / ₹149 तक',
     '₹150 – ₹299',
     '₹300 – ₹399',
     '₹400 or more / ₹400 या ज़्यादा']);

  choice(form, 'P14. What worries you most about using it?\nइसे इस्तेमाल करने में आपकी सबसे बड़ी चिंता क्या है?',
    ['Price / कीमत',
     'Comfort / पहनने में आराम',
     'Charging it / चार्ज करना',
     'Using the app / ऐप चलाना',
     'Privacy of my data / मेरी जानकारी की गोपनीयता',
     'No worry / कोई चिंता नहीं']);

  paragraph(form, 'P15. Any suggestion for us?\nहमारे लिए कोई सुझाव?');

  // ═══ DOCTOR · BACKGROUND ══════════════════════════════════════════
  const doctorPage = form.addPageBreakItem()
    .setTitle('Your practice / आपकी प्रैक्टिस');
  // Applies to the page ABOVE this break: patients submit here.
  doctorPage.setGoToPage(FormApp.PageNavigationType.SUBMIT);

  text(form, 'D1. Name (optional)\nनाम (ज़रूरी नहीं)', false);

  choice(form, 'D2. Specialty\nविशेषज्ञता',
    ['General Physician / जनरल फिजिशियन',
     'Diabetologist / डायबेटोलॉजिस्ट',
     'Endocrinologist / एंडोक्राइनोलॉजिस्ट',
     'Podiatrist / पोडियाट्रिस्ट',
     'Surgeon / सर्जन']).showOtherOption(true);

  choice(form, 'D3. How often do you examine the feet of patients with diabetes?\nआप शुगर के मरीजों के पैरों की जाँच कितनी बार करते हैं?',
    ['Every visit / हर विज़िट पर',
     'Once or twice a year / साल में 1–2 बार',
     'Only if the patient complains / सिर्फ़ शिकायत होने पर',
     'Rarely / बहुत कम']);

  checkboxes(form, 'D4. What makes regular foot screening difficult?\nनियमित पैर जाँच में क्या मुश्किल आती है?',
    ['Not enough time / समय की कमी',
     'No equipment / उपकरण नहीं',
     'Patients do not come for follow-up / मरीज दोबारा नहीं आते',
     'Patients do not notice symptoms / मरीज को लक्षण पता नहीं चलते',
     'No major difficulty / कोई बड़ी मुश्किल नहीं']);

  // ═══ DOCTOR · IDEA + FEEDBACK ═════════════════════════════════════
  form.addPageBreakItem().setTitle('Meet ' + INSOLE + ' / मिलिए ' + INSOLE + ' से');

  addProductIntro(form);

  checkboxes(form, 'D5. Which readings would help you make decisions?\nकौन-सी जानकारी आपको निर्णय लेने में मदद करेगी?',
    ['Pressure at foot sites / पैर के हिस्सों पर दबाव',
     'Skin temperature, left vs right / त्वचा का तापमान, बायाँ बनाम दायाँ',
     'Humidity inside the shoe / जूते के अंदर नमी',
     'Steps and wearing time / कदम और पहनने का समय',
     'Patient-reported symptoms / मरीज के बताए लक्षण']);

  choice(form, 'D6. Could early alerts help you act sooner?\nक्या शुरुआती अलर्ट से आप जल्दी कदम उठा पाएँगे?', YES_MAYBE_NO);

  choice(form, 'D7. Would a record of changes over time help you follow up and track recovery?\nक्या समय के साथ हुए बदलावों का रिकॉर्ड फ़ॉलो-अप और रिकवरी देखने में मदद करेगा?', YES_MAYBE_NO);

  choice(form, 'D8. Would you use a doctor dashboard to review your patients?\nक्या आप अपने मरीजों को देखने के लिए डॉक्टर डैशबोर्ड इस्तेमाल करेंगे?', YES_MAYBE_NO);

  choice(form, 'D9. How many alerts per week could you realistically review?\nहर हफ़्ते आप कितने अलर्ट देख सकते हैं?',
    ['Up to 5 / 5 तक', '6–15', '16–30', 'More than 30 / 30 से ज़्यादा', 'None / एक भी नहीं']);

  form.addScaleItem()
    .setTitle('D10. How likely are you to recommend ' + BRAND + ' to your patients?\nआप अपने मरीजों को ' + BRAND + ' की सलाह देने की कितनी संभावना रखते हैं?')
    .setBounds(1, 5)
    .setLabels('Not likely / नहीं', 'Very likely / ज़रूर')
    .setRequired(true);

  choice(form, 'D11. Would you join a small pilot study?\nक्या आप एक छोटे पायलट अध्ययन में शामिल होंगे?', YES_MAYBE_NO);

  text(form, 'D12. If yes or maybe, how can we contact you? (optional)\nअगर हाँ या शायद, तो आपसे कैसे संपर्क करें? (ज़रूरी नहीं)', false);

  paragraph(form, 'D13. What should we improve or add?\nहमें क्या सुधारना या जोड़ना चाहिए?');

  // ═══ ROUTING ══════════════════════════════════════════════════════
  consent.setChoices([
    consent.createChoice('Yes, I agree / हाँ, मैं सहमत हूँ', rolePage),
    consent.createChoice('No, I do not agree / नहीं, मैं सहमत नहीं हूँ',
      FormApp.PageNavigationType.SUBMIT),
  ]);

  role.setChoices([
    role.createChoice('I am a patient or family member / मैं मरीज या परिवार का सदस्य हूँ', patientPage),
    role.createChoice('I am a doctor / मैं डॉक्टर हूँ', doctorPage),
  ]);

  // ═══ ACCESS + RESPONSE SHEET ══════════════════════════════════════
  try {
    form.setRequireLogin(false); // only exists for work / school accounts
  } catch (e) {
    Logger.log('Login setting skipped (personal Google account).');
  }

  if (form.supportsAdvancedResponderPermissions()) {
    form.setPublished(true);
  }

  const sheet = SpreadsheetApp.create(BRAND + ' · Survey Responses');
  form.setDestination(FormApp.DestinationType.SPREADSHEET, sheet.getId());

  Logger.log('EDIT LINK:  ' + form.getEditUrl());
  Logger.log('SHARE LINK: ' + form.getPublishedUrl());
  Logger.log('RESPONSES:  ' + sheet.getUrl());
}

// ── Same product description for patients and doctors ───────────────
function addProductIntro(form) {
  form.addSectionHeaderItem()
    .setTitle('Your feet can\'t tell you. Your insoles can.\nपैर नहीं बता पाते, पर इनसोल बता सकता है।')
    .setHelpText(
      INSOLE + ' is a smart insole that goes inside your own shoes. It measures ' +
      'pressure, skin temperature, humidity and steps. The ' + BRAND + ' app ' +
      '(English and Hindi, with voice) shows what changed, and a doctor can ' +
      'review the warning.\n\n' +
      INSOLE + ' एक स्मार्ट इनसोल है जो आपके अपने जूतों के अंदर लगता है। यह दबाव, ' +
      'त्वचा का तापमान, नमी और कदम मापता है। ' + BRAND + ' ऐप (अंग्रेज़ी और हिन्दी, ' +
      'आवाज़ के साथ) बताता है कि क्या बदला, और डॉक्टर चेतावनी देख सकते हैं।\n\n' +
      'It is a prototype. It warns early; it does not diagnose or replace a doctor.\n' +
      'यह अभी एक प्रोटोटाइप है। यह पहले से सावधान करता है; बीमारी की पहचान या ' +
      'डॉक्टर की जगह नहीं लेता।'
    );
}

// ── Helpers ─────────────────────────────────────────────────────────
function choice(form, title, options, required = true) {
  return form.addMultipleChoiceItem()
    .setTitle(title)
    .setChoiceValues(options)
    .setRequired(required);
}

function checkboxes(form, title, options) {
  return form.addCheckboxItem()
    .setTitle(title)
    .setChoiceValues(options)
    .setRequired(true);
}

function text(form, title, required) {
  return form.addTextItem().setTitle(title).setRequired(required);
}

function paragraph(form, title) {
  return form.addParagraphTextItem().setTitle(title).setRequired(false);
}
