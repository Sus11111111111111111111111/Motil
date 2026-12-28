import Foundation

struct Source: Identifiable, Equatable {
    var id: String
    var title: String
    var publisher: String
    var url: String
}

enum Sources {
    static let byID: [String: Source] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    static let all: [Source] = [
        s("phone", "Smartphone use on the toilet and the risk of hemorrhoids", "PLOS One, 2025", "https://pmc.ncbi.nlm.nih.gov/articles/PMC12407481"),
        s("sit", "How to prevent hemorrhoids", "Cleveland Clinic", "https://health.clevelandclinic.org/how-to-prevent-hemorrhoids"),
        s("bristol", "Stool form scale as a useful guide to intestinal transit time", "Lewis and Heaton, 1997", "https://pubmed.ncbi.nlm.nih.gov/9299672/"),
        s("transit", "Blue poo: impact of gut transit time on the gut microbiome", "Gut, 2021", "https://pmc.ncbi.nlm.nih.gov/articles/PMC8349893"),
        s("color", "Stool color: When to worry", "Mayo Clinic", "https://www.mayoclinic.org/stool-color/expert-answers/faq-20058080"),
        s("undigested", "Undigested food in stool: What does it mean?", "Mayo Clinic", "https://www.mayoclinic.org/healthy-lifestyle/nutrition-and-healthy-eating/expert-answers/popcorn/faq-20058093"),
        s("frequency", "Assessment of normal bowel habits: the Popcol study", "Scand J Gastroenterol, 2010", "https://pubmed.ncbi.nlm.nih.gov/20205503/"),
        s("nhanes", "Normal bowel frequency and consistency in US adults", "Am J Gastroenterol, 2018", "https://pubmed.ncbi.nlm.nih.gov/28762379/"),
        s("footstool", "Implementation of a defecation posture modification device", "J Clin Gastroenterol, 2019", "https://news.osu.edu/ohio-state-research-finds-toilet-stool-may-solve-common-bowel-issues/"),
        s("hem", "Treatment of hemorrhoids", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/hemorrhoids/treatment"),
        s("hemtime", "How long do hemorrhoids last?", "GoodRx", "https://www.goodrx.com/conditions/hemorrhoids/how-long-do-hemorrhoids-last"),
        s("hemop", "Hemorrhoidectomy", "Cleveland Clinic", "https://my.clevelandclinic.org/health/procedures/hemorrhoidectomy"),
        s("band", "Rubber band ligation: what to expect at home", "MyHealth Alberta", "https://myhealth.alberta.ca/Health/aftercareinformation/pages/conditions.aspx?hwid=ud1361"),
        s("fissure", "Anal fissure: diagnosis and treatment", "Mayo Clinic", "https://www.mayoclinic.org/diseases-conditions/anal-fissure/diagnosis-treatment/drc-20351430"),
        s("fissurecc", "Anal fissure", "Cleveland Clinic", "https://my.clevelandclinic.org/health/diseases/13177-anal-fissures"),
        s("fissureguide", "Management of anal fissures: ASCRS guideline summary", "American Family Physician, 2024", "https://www.aafp.org/afp/2024/0200/practice-guidelines-anal-fissures.html"),
        s("abscess", "Anorectal abscess surgery: what to expect at home", "MyHealth Alberta", "https://myhealth.alberta.ca/health/aftercareinformation/pages/conditions.aspx?hwid=ud1343"),
        s("fistula", "Anal fistulotomy: what to expect at home", "MyHealth Alberta", "https://myhealth.alberta.ca/health/AfterCareInformation/pages/conditions.aspx?hwid=ud1325"),
        s("thrombosed", "Hemorrhoidectomy for thrombosed external hemorrhoids", "American Family Physician", "https://www.aafp.org/pubs/afp/issues/2002/0415/p1629.html"),
        s("fistulacc", "Anal fistula repair surgery", "Cleveland Clinic", "https://my.clevelandclinic.org/health/procedures/anal-fistula-repair-surgery"),
        s("lis", "Lateral internal sphincterotomy: what to expect at home", "MyHealth Alberta", "https://myhealth.alberta.ca/Health/aftercareinformation/pages/conditions.aspx?hwid=ud1292"),
        s("skintag", "Anal skin tags", "Medical News Today", "https://www.medicalnewstoday.com/articles/321769.php"),
        s("warts", "Anogenital warts: treatment guidelines", "CDC", "https://www.cdc.gov/std/treatment-guidelines/anogenital-warts.htm"),
        s("proctitis", "Definition and facts for proctitis", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/proctitis/definition-facts"),
        s("proctitistx", "Treatment for proctitis", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/proctitis/treatment"),
        s("prolapse", "Rectal prolapse surgery", "Cleveland Clinic", "https://my.clevelandclinic.org/health/treatments/4550-rectal-prolapse-surgery-rectopexy"),
        s("prolapseop", "Surgical techniques used to treat rectal prolapse", "Mayo Clinic", "https://newsnetwork.mayoclinic.org/discussion/mayo-clinic-q-and-a-surgical-techniques-used-to-treat-rectal-prolapse/"),
        s("pilonidal", "Pilonidal sinus: treatment", "NHS", "https://www.nhs.uk/conditions/pilonidal-sinus/treatment/"),
        s("stenosis", "Anal stenosis", "Cleveland Clinic", "https://my.clevelandclinic.org/health/diseases/anal-stenosis"),
        s("anoplasty", "Anoplasty", "Cleveland Clinic", "https://my.clevelandclinic.org/health/treatments/24282-anoplasty"),
        s("rectalulcer", "Solitary rectal ulcer syndrome: treatment", "Mayo Clinic", "https://www.mayoclinic.org/diseases-conditions/rectal-ulcer/diagnosis-treatment/drc-20377754"),
        s("levator", "Levator syndrome", "Merck Manual", "https://www.merckmanuals.com/professional/gastrointestinal-disorders/anorectal-disorders/levator-syndrome"),
        s("analpain", "Chronic anal pain: causes, diagnosis and treatment", "Cleveland Clinic Journal of Medicine, 2022", "https://www.ccjm.org/content/89/6/336"),
        s("dyssynergia", "Biofeedback compared with laxatives for pelvic floor dyssynergia", "Gastroenterology, 2006", "https://pubmed.ncbi.nlm.nih.gov/16530506/"),
        s("rectocele", "Rectocele repair", "Cleveland Clinic", "https://my.clevelandclinic.org/health/treatments/16610-rectocele-repair"),
        s("impaction", "Fecal impaction", "Cleveland Clinic", "https://my.clevelandclinic.org/health/diseases/23085-fecal-impaction"),
        s("pinworm", "Clinical overview of pinworm infection", "CDC", "https://www.cdc.gov/pinworm/hcp/clinical-overview/index.html"),
        s("itch", "Anal itch (pruritus ani)", "Harvard Health", "https://www.health.harvard.edu/a_to_z/anal-itch-pruritus-ani-a-to-z"),
        s("gastro", "Viral gastroenteritis: definition and facts", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/viral-gastroenteritis/definition-facts"),
        s("diarrhea", "Symptoms and causes of diarrhea", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/diarrhea/symptoms-causes"),
        s("constipation", "Treatment for constipation", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/constipation/treatment"),
        s("constipationnhs", "Constipation", "NHS", "https://www.nhs.uk/conditions/constipation/"),
        s("fiber", "Eating, diet, and nutrition for constipation", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/constipation/eating-diet-nutrition"),
        s("kiwi", "Kiwifruit, psyllium and prunes: which one is better?", "Monash University", "https://monashfodmap.com/blog/research-update-kiwifruit-psyllium-and-prunes-which-one-better-constipation"),
        s("diverticulitis", "Diverticulitis", "Cleveland Clinic", "https://my.clevelandclinic.org/health/diseases/10352-diverticulitis"),
        s("diverticular", "Eating, diet, and nutrition for diverticular disease", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/diverticulosis-diverticulitis/eating-diet-nutrition"),
        s("ibs", "Treatment for irritable bowel syndrome", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/irritable-bowel-syndrome/treatment"),
        s("ibsdiet", "Eating, diet, and nutrition for IBS", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/irritable-bowel-syndrome/eating-diet-nutrition"),
        s("uc", "Ulcerative colitis", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/ulcerative-colitis"),
        s("crohns", "Crohn's disease", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/crohns-disease"),
        s("celiac", "Treatment for celiac disease", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/celiac-disease/treatment"),
        s("celiacheal", "Mucosal recovery in adults with celiac disease", "Am J Gastroenterol, 2010", "https://pubmed.ncbi.nlm.nih.gov/20145607/"),
        s("ulcer", "Peptic ulcer", "MedlinePlus", "https://medlineplus.gov/ency/article/000206.htm"),
        s("gerd", "GER and GERD in adults", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/acid-reflux-ger-gerd-adults"),
        s("lactose", "Lactose intolerance", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/lactose-intolerance"),
        s("incontinence", "Treatment of fecal incontinence", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/bowel-control-problems-fecal-incontinence/treatment"),
        s("loperamide", "FDA warning on high doses of loperamide", "FDA", "https://www.fda.gov/drugs/drug-safety-and-availability/fda-drug-safety-communication-fda-warns-about-serious-heart-problems-high-doses-antidiarrheal"),
        s("rectiv", "Nitroglycerin rectal ointment prescribing information", "Drugs.com", "https://www.drugs.com/pro/rectiv-ointment.html"),
        s("povidone", "Povidone-iodine solution: drug label", "DailyMed", "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=a7b635d0-9109-4cd6-9b96-fba0d76464fc"),
        s("barrier", "Anorectal cream (petrolatum and zinc oxide): drug label", "Drugs.com", "https://www.drugs.com/pro/anorectal-cream.html"),
        s("phenylephrine", "Hemorrhoidal ointment with phenylephrine: drug label", "DailyMed", "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=105095e3-843e-4153-adc9-266dd14929a2"),
        s("clotrimazole", "Clotrimazole cream, spray and solution", "NHS", "https://www.nhs.uk/medicines/clotrimazole/common-questions-about-clotrimazole-cream-spray-and-solution"),
        s("tripleantibiotic", "Neomycin, polymyxin and bacitracin topical", "MedlinePlus", "https://medlineplus.gov/druginfo/meds/a601098.html"),
        s("phlebotonics", "Phlebotonics for haemorrhoids", "Cochrane Review, 2012", "https://doi.org/10.1002/14651858.CD004322.pub3"),
        s("hemdischarge", "Hemorrhoidectomy discharge care", "Drugs.com", "https://drugs.com/cg/hemorrhoidectomy-discharge-care.html"),
        s("hcr", "Hydrocortisone rectal", "MedlinePlus", "https://medlineplus.gov/druginfo/meds/a617001.html"),
        s("peg", "MiraLAX label", "DailyMed", "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=1771d3bf-954d-49ea-b260-3d356e5dcfa5"),
        s("bismuth", "Bismuth subsalicylate", "MedlinePlus", "https://medlineplus.gov/druginfo/meds/a607040.html"),
        s("laxatives", "Laxatives", "NHS", "https://www.nhs.uk/medicines/laxatives/"),
        s("applehr", "Monitor your heart rate with Apple Watch", "Apple", "https://support.apple.com/en-us/120277"),
        s("valsalva", "Blood pressure and heart rate during defecation", "American Heart Journal, 1974 (via PubMed)", "https://pubmed.ncbi.nlm.nih.gov/?term=Littler+Honour+Sleight+micturition+defaecation"),
        s("fiberkids", "Daily nutritional goals by age and sex", "Dietary Guidelines for Americans, 2020-2025", "https://www.dietaryguidelines.gov/sites/default/files/2020-12/Dietary_Guidelines_for_Americans_2020-2025.pdf"),
        s("waterkids", "Choose water for healthy hydration", "American Academy of Pediatrics", "https://www.healthychildren.org/English/healthy-living/nutrition/Pages/Choose-Water-for-Healthy-Hydration.aspx"),
        s("constipationkids", "Treatment for constipation in children", "NIDDK", "https://www.niddk.nih.gov/health-information/digestive-diseases/constipation-children/treatment"),
    ]

    private static func s(_ id: String, _ title: String, _ publisher: String, _ url: String) -> Source {
        Source(id: id, title: title, publisher: publisher, url: url)
    }
}
