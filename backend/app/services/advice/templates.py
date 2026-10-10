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


def scanned_texts() -> list[str]:
    return [DISCLAIMER, *DAILY_TIPS, *LITERACY_NOTES, *TEMPLATES.values()]
