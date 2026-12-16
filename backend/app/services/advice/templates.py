"""Static advice copy. The forbidden-term test scans every string in this module."""

DISCLAIMER = "Bu içerik genel bilgilendirme amaçlıdır, yatırım tavsiyesi değildir."

DAILY_TIPS: tuple[str, ...] = (
    "Gelir ve gideri aynı yerde görmek, ayın nereye gittiğini fark etmeyi kolaylaştırır.",
    "Küçük ve düzenli kayıt, ay sonunda sürpriz yaşamamanı sağlar.",
    "Sabit yükler arttıkça elindeki esneklik azalır. Listeyi ara sıra gözden geçir.",
    "Birikim hedefi, giderinin birkaç aylık tutarı kadar bir tampon olarak düşünülebilir.",
    "Harcamayı ertesi güne bırakmak yerine, bugünkü tutarı kaydetmek resmi net tutar.",
)

LITERACY_NOTES: tuple[str, ...] = (
    "Risk ve beklenen getiri genelde birlikte artar. Tek bir alana yığmak yerine çeşitlendirmek, dalgalanmayı yayar.",
    "Vade uzadıkça kısa süreli iniş çıkışın etkisi azalabilir. Enflasyon, bugünkü paranın ileride alabileceği şeyi azaltır.",
    "Getiri değerlendirirken fiyatın kendisi yetmez. Enflasyondan sonra elde kalan reel değişime de bakılır.",
)

TEMPLATES: dict[str, str] = {
    "overspend_title": "Giderler geliri aştı",
    "overspend_body": "Bu ay giderlerin gelirini {over} ₺ aştı. En yüksek payı {category} aldı (%{share}).",
    "overspend_body_plain": "Bu ay giderlerin gelirini {over} ₺ aştı.",
    "share_title": "Bir kategori öne çıkıyor",
    "share_body": "Harcamalarının %{share}'i {category} kategorisinde. Genel bir çerçeve olarak ihtiyaçlar %50, istekler %30, tasarruf %20 yaklaşımı kullanılır.",
    "buffer_title": "Tampon hedefin altında",
    "buffer_body": "Üç aylık gider tamponu hedefin {target} ₺. Şu anki birikimin bu hedefin %{ratio}'ine denk geliyor.",
    "fixed_title": "Sabit yük yüksek",
    "fixed_body": "Sabit giderlerin gelirinin %{ratio}'ini oluşturuyor. Sabit yük arttıkça esneklik azalır.",
    "habit_title": "Alışkanlık maliyeti",
    "habit_body": "Bu ay alışkanlık harcamaların gelirinin %{ratio}'i. Bu hızla yıllık tutar {yearly} ₺.",
    "trend_title": "Harcama artışı",
    "trend_body": "{category} harcaman geçen aya göre %{change} arttı.",
    "saving_title": "Ayırma payın belirgin",
    "saving_body": "Bu ay gelirinin %{ratio}'ini ayırmış görünüyorsun.",
    "locked_title": "Bu tavsiyeyi açmak için {name}",
    "literacy_title": "Genel kavram",
}


# Ten general notes. No product names; the guardrail test scans every string.
CATALOG: tuple[tuple[str, str, str], ...] = (
    (
        "tip-buffer",
        "Acil durum birikimi",
        "Zorunlu giderlerinin birkaç aylık karşılığını ayrı bir yerde tut. Beklenmedik bir masraf çıktığında önce bu tutara başvurursun. Ne kadar ayıracağını kendi giderine göre sen belirle.",
    ),
    (
        "tip-split",
        "Geliri üçe ayır",
        "Gelirini ihtiyaç, istek ve kenara ayırma diye üçe bölmeyi dene. 50, 30 ve 20 bir başlangıç oranıdır. Kendi gelirin yetmiyorsa oranları kaydır; önemli olan üçünü de görünür tutmak.",
    ),
    (
        "tip-pay-yourself",
        "Önce ayır, sonra harca",
        "Maaş yatınca önce kenara koymak istediğin tutarı ayır. Kalan parayla harcamanı planlamak, ay sonunda ne kaldığına bakmaktan daha düzenli bir yol. Ayırdığın tutar küçük de olsa düzenli olsun.",
    ),
    (
        "tip-card",
        "Asgari ödemeyle yetinme",
        "Kart borcunda yalnız asgari tutarı ödemek, borcun daha uzun süre faiz biriktirmesine yol açar. Ödeyebildiğin kadarını, en azından asgarinin üstünü kapatmaya çalış. Yeni harcamayı borç kapanmadan eklememek işi kolaylaştırır.",
    ),
    (
        "tip-debt",
        "Borçları sırayla kapat",
        "Birden fazla borcun varsa tek bir sıraya koy. Ya en küçük bakiyeyi kapatıp hız al ya da faizi yüksek olanı öne al. Hepsine birden az az dağılmak, hangisinin bittiğini gizler.",
    ),
    (
        "tip-repeat",
        "Tekrarlayan ödemeleri gözden geçir",
        "Her ay kendiliğinden çıkan abonelik ve benzeri ödemeleri ayda bir listele. Kullanmadığın hizmeti kapatmak, aynı tutarı kenara koymuş kadar yer açar. Yeni bir tekrarlayan ödeme eklemeden önce eskisini azalt.",
    ),
    (
        "tip-wait",
        "Almadan önce bir gün bekle",
        "Plansız bir alışverişi bir gün ertele. Süre dolunca hâlâ istiyorsan al. Dürtüyle alınan şeylerin çoğu bu kısa bekleyişte önemini kaybeder. Listeyle çıkmak da aynı işe yarar.",
    ),
    (
        "tip-bills",
        "Faturaları son güne bırakma",
        "Son güne kalan fatura gecikme bedeli doğurabilir. Ödeme gününü bir hatırlatmayla eşleştirmek bu bedeli önler. Otomatik ödeme kullanıyorsan hesabında o gün yeterli tutar olsun.",
    ),
    (
        "tip-compare",
        "Büyük alımda fiyatı karşılaştır",
        "Yüksek tutarlı bir alımda birkaç fiyatı yan yana koy. Aynı ürünün kampanya dönemini beklemek daha düşük bir tutarla almanı sağlayabilir. Acele karar, karşılaştırma fırsatını kapatır.",
    ),
    (
        "tip-track",
        "Gelir ve gideri düzenli kaydet",
        "Küçük tutarları da yazmak, ayın nereye gittiğini görünür kılar. Haftada bir özete bakmak, sapmayı ay sonunda değil erkenden gösterir. Takip ettiğin harcamayı yönetmek daha kolaydır.",
    ),
)


def scanned_texts() -> list[str]:
    catalog = [part for row in CATALOG for part in row[1:]]
    return [DISCLAIMER, *DAILY_TIPS, *LITERACY_NOTES, *TEMPLATES.values(), *catalog]
