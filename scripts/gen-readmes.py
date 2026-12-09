#!/usr/bin/env python3
"""Generates docs/README.<lang>.md for the 14 languages that have no hand-written
README. README.md (zh-Hant) and README.en.md are maintained by hand."""
import pathlib
root = pathlib.Path(__file__).resolve().parent.parent
L = ["zh-Hans","ja","ko","es","fr","de","pt-BR","it","ru","tr","nl","id","vi","ar"]
NAMES = {"zh-Hant":"繁體中文","en":"English","zh-Hans":"简体中文","ja":"日本語","ko":"한국어","es":"Español","fr":"Français","de":"Deutsch","pt-BR":"Português (Brasil)","it":"Italiano","ru":"Русский","tr":"Türkçe","nl":"Nederlands","id":"Bahasa Indonesia","vi":"Tiếng Việt","ar":"العربية"}
T = """
tagline | macOS 上的只读 Markdown 阅读器：标题、表格、Mermaid 图表、代码高亮与 KaTeX 数学公式，全部在本地渲染。 | macOS 用の読み取り専用 Markdown ビューア。見出し、表、Mermaid 図、コードのハイライト、KaTeX 数式をすべてローカルで表示します。 | macOS용 읽기 전용 Markdown 뷰어. 제목, 표, Mermaid 다이어그램, 코드 하이라이트, KaTeX 수식을 모두 로컬에서 렌더링합니다. | Visor de Markdown de solo lectura para macOS: encabezados, tablas, diagramas Mermaid, resaltado de código y fórmulas KaTeX, todo renderizado en local. | Visionneuse Markdown en lecture seule pour macOS : titres, tableaux, diagrammes Mermaid, coloration du code et formules KaTeX, le tout rendu en local. | Schreibgeschützter Markdown-Viewer für macOS: Überschriften, Tabellen, Mermaid-Diagramme, Code-Hervorhebung und KaTeX-Formeln, alles lokal dargestellt. | Leitor de Markdown somente leitura para macOS: títulos, tabelas, diagramas Mermaid, destaque de código e fórmulas KaTeX, tudo renderizado localmente. | Visualizzatore Markdown di sola lettura per macOS: titoli, tabelle, diagrammi Mermaid, evidenziazione del codice e formule KaTeX, tutto renderizzato in locale. | Программа для чтения Markdown на macOS: заголовки, таблицы, диаграммы Mermaid, подсветка кода и формулы KaTeX — всё отображается локально. | macOS için salt okunur Markdown görüntüleyici: başlıklar, tablolar, Mermaid diyagramları, kod vurgulama ve KaTeX formülleri, hepsi yerel olarak işlenir. | Alleen-lezen Markdown-viewer voor macOS: koppen, tabellen, Mermaid-diagrammen, codemarkering en KaTeX-formules, alles lokaal weergegeven. | Penampil Markdown hanya-baca untuk macOS: judul, tabel, diagram Mermaid, penyorotan kode, dan rumus KaTeX, semuanya dirender secara lokal. | Trình xem Markdown chỉ đọc cho macOS: tiêu đề, bảng, sơ đồ Mermaid, tô sáng mã và công thức KaTeX, tất cả đều được kết xuất cục bộ. | عارض Markdown للقراءة فقط على macOS: عناوين وجداول ومخططات Mermaid وتلوين الشيفرة ومعادلات KaTeX، كلها تُعرض محليًا.
h_features | 功能 | 機能 | 기능 | Características | Fonctionnalités | Funktionen | Recursos | Funzionalità | Возможности | Özellikler | Functies | Fitur | Tính năng | الميزات
f1 | GitHub 风格 Markdown：表格、任务列表、脚注 | GitHub 風 Markdown：表、タスクリスト、脚注 | GitHub 스타일 Markdown: 표, 작업 목록, 각주 | Markdown estilo GitHub: tablas, listas de tareas y notas al pie | Markdown façon GitHub : tableaux, listes de tâches, notes de bas de page | GitHub-Markdown: Tabellen, Aufgabenlisten, Fußnoten | Markdown estilo GitHub: tabelas, listas de tarefas e notas de rodapé | Markdown in stile GitHub: tabelle, elenchi di attività, note a piè di pagina | Markdown в стиле GitHub: таблицы, списки задач, сноски | GitHub tarzı Markdown: tablolar, görev listeleri, dipnotlar | Markdown in GitHub-stijl: tabellen, takenlijsten, voetnoten | Markdown gaya GitHub: tabel, daftar tugas, catatan kaki | Markdown kiểu GitHub: bảng, danh sách việc cần làm, chú thích cuối trang | Markdown بنمط GitHub: جداول وقوائم مهام وهوامش سفلية
f2 | Mermaid 图表，支持全屏平移与缩放 | Mermaid 図を全画面でパン・ズーム | Mermaid 다이어그램, 전체 화면 이동 및 확대/축소 | Diagramas Mermaid con desplazamiento y zoom a pantalla completa | Diagrammes Mermaid avec déplacement et zoom en plein écran | Mermaid-Diagramme mit Vollbild, Verschieben und Zoomen | Diagramas Mermaid com panorâmica e zoom em tela cheia | Diagrammi Mermaid con spostamento e zoom a schermo intero | Диаграммы Mermaid с панорамированием и масштабированием на весь экран | Tam ekranda kaydırma ve yakınlaştırma destekli Mermaid diyagramları | Mermaid-diagrammen met verschuiven en zoomen op volledig scherm | Diagram Mermaid dengan geser dan zoom layar penuh | Sơ đồ Mermaid với kéo và thu phóng toàn màn hình | مخططات Mermaid مع التحريك والتكبير بملء الشاشة
f3 | 代码高亮（190 多种语言），悬停即可复制 | コードのハイライト（190 以上の言語）、ホバーでコピー | 코드 하이라이트(190개 이상 언어), 마우스를 올리면 복사 | Resaltado de código (más de 190 lenguajes) con copia al pasar el cursor | Coloration du code (190+ langages) avec copie au survol | Code-Hervorhebung (190+ Sprachen) mit Kopieren per Mouseover | Destaque de código (190+ linguagens) com cópia ao passar o mouse | Evidenziazione del codice (190+ linguaggi) con copia al passaggio del mouse | Подсветка кода (более 190 языков) с копированием при наведении | Kod vurgulama (190+ dil), üzerine gelince kopyalama | Codemarkering (190+ talen) met kopiëren bij aanwijzen | Penyorotan kode (190+ bahasa) dengan salin saat kursor diarahkan | Tô sáng mã (hơn 190 ngôn ngữ), sao chép khi rê chuột | تلوين الشيفرة (أكثر من 190 لغة) مع النسخ عند تمرير المؤشر
f4 | KaTeX 数学公式，行内与独立公式 | KaTeX 数式（インラインとディスプレイ） | KaTeX 수식(인라인 및 디스플레이) | Fórmulas KaTeX, en línea y en bloque | Formules KaTeX, en ligne et en bloc | KaTeX-Formeln, im Text und abgesetzt | Fórmulas KaTeX, inline e em bloco | Formule KaTeX, in linea e a blocco | Формулы KaTeX, строчные и выносные | KaTeX formülleri, satır içi ve blok | KaTeX-formules, inline en als blok | Rumus KaTeX, sebaris dan blok | Công thức KaTeX, nội dòng và khối | معادلات KaTeX، ضمن السطر ومنفصلة
f5 | 大纲侧边栏，随滚动同步，显示字数与阅读时间 | スクロール連動のアウトラインサイドバー、文字数と読了時間の表示 | 스크롤과 동기화되는 개요 사이드바, 단어 수와 읽는 시간 표시 | Barra lateral de esquema sincronizada con el desplazamiento, con recuento de palabras y tiempo de lectura | Barre latérale de plan synchronisée avec le défilement, nombre de mots et temps de lecture | Gliederungs-Seitenleiste mit Scroll-Sync, Wortanzahl und Lesezeit | Barra lateral de estrutura sincronizada com a rolagem, contagem de palavras e tempo de leitura | Barra laterale della struttura sincronizzata con lo scorrimento, conteggio parole e tempo di lettura | Боковая панель структуры с синхронной прокруткой, счётчиком слов и временем чтения | Kaydırmayla eşleşen anahat kenar çubuğu, kelime sayısı ve okuma süresi | Overzichtskolom die meescrolt, met woordenaantal en leestijd | Bilah sisi kerangka yang sinkron dengan gulir, jumlah kata, dan waktu baca | Thanh bên dàn ý đồng bộ khi cuộn, kèm số từ và thời gian đọc | شريط جانبي للمخطط متزامن مع التمرير مع عدد الكلمات ووقت القراءة
f6 | 文件更改时自动重新载入 | ファイルの変更を自動で再読み込み | 파일이 바뀌면 자동으로 다시 불러오기 | Recarga automática cuando cambia el archivo | Rechargement automatique quand le fichier change | Automatisches Neuladen bei Dateiänderungen | Recarregamento automático quando o arquivo muda | Ricaricamento automatico quando il file cambia | Автоматическая перезагрузка при изменении файла | Dosya değişince otomatik yeniden yükleme | Automatisch herladen wanneer het bestand verandert | Muat ulang otomatis saat berkas berubah | Tự động tải lại khi tệp thay đổi | إعادة تحميل تلقائية عند تغيّر الملف
f7 | 导出为单页连续 PDF | 1 ページ連続の PDF に書き出し | 한 페이지로 이어지는 PDF로 내보내기 | Exportación a un único PDF continuo | Export en un seul PDF continu | Export als einseitiges, durchgehendes PDF | Exportação para um único PDF contínuo | Esportazione in un unico PDF continuo | Экспорт в один непрерывный PDF | Tek sayfa sürekli PDF olarak dışa aktarma | Exporteren naar één doorlopende pdf | Ekspor ke satu PDF berkelanjutan | Xuất ra một PDF liên tục | تصدير إلى ملف PDF واحد متصل
f8 | 浅色/深色主题，可调字体、字号、行高与行宽 | ライト／ダークテーマ、フォント・サイズ・行の高さ・行の長さを調整可能 | 라이트/다크 테마, 글꼴·크기·줄 높이·줄 길이 설정 | Temas claro y oscuro; fuente, tamaño, interlineado y longitud de línea ajustables | Thèmes clair et sombre ; police, taille, interligne et longueur de ligne réglables | Helles und dunkles Design; Schrift, Größe, Zeilenhöhe und Zeilenlänge einstellbar | Temas claro e escuro; fonte, tamanho, altura e largura da linha ajustáveis | Temi chiaro e scuro; carattere, dimensione, altezza e lunghezza riga regolabili | Светлая и тёмная темы; настраиваемые шрифт, размер, интервал и длина строки | Açık ve koyu temalar; yazı tipi, boyut, satır yüksekliği ve uzunluğu ayarlanabilir | Licht en donker thema; lettertype, grootte, regelhoogte en regellengte instelbaar | Tema terang dan gelap; font, ukuran, tinggi baris, dan panjang baris dapat diatur | Giao diện sáng/tối; tùy chỉnh phông chữ, cỡ chữ, chiều cao và độ dài dòng | سمتان فاتحة وداكنة؛ الخط والحجم وارتفاع السطر وطوله قابلة للضبط
f9 | 快速查看预览：在 Finder 中按空格键 | クイックルック：Finder でスペースキーを押してプレビュー | 퀵 룩 미리보기: Finder에서 스페이스바 누르기 | Vista rápida: pulsa la barra espaciadora en Finder | Aperçu rapide : appuyez sur la barre d'espace dans le Finder | Übersicht: Leertaste im Finder drücken | Visualização Rápida: pressione Espaço no Finder | Anteprima rapida: premi la barra spaziatrice nel Finder | Быстрый просмотр: нажмите пробел в Finder | Hızlı Bakış: Finder'da Boşluk tuşuna basın | Weergave: druk op de spatiebalk in de Finder | Quick Look: tekan Spasi di Finder | Xem nhanh: nhấn Phím cách trong Finder | النظرة السريعة: اضغط على مفتاح المسافة في Finder
f10 | 16 种界面语言，即时切换 | 16 の表示言語を即時に切り替え | 16개 인터페이스 언어, 즉시 전환 | 16 idiomas de interfaz, con cambio inmediato | 16 langues d'interface, changement instantané | 16 Oberflächensprachen, sofort umschaltbar | 16 idiomas de interface, com troca instantânea | 16 lingue dell'interfaccia, con cambio immediato | 16 языков интерфейса с мгновенным переключением | 16 arayüz dili, anında geçiş | 16 interfacetalen, direct te wisselen | 16 bahasa antarmuka, dapat diganti seketika | 16 ngôn ngữ giao diện, chuyển đổi tức thì | 16 لغة للواجهة مع تبديل فوري
f11 | 完全离线，不发出任何网络请求 | 完全オフライン。ネットワーク通信は一切なし | 완전 오프라인, 네트워크 요청 없음 | Totalmente sin conexión: ninguna solicitud de red | Entièrement hors ligne : aucune requête réseau | Komplett offline: keine Netzwerkanfragen | Totalmente offline: nenhuma requisição de rede | Completamente offline: nessuna richiesta di rete | Полностью офлайн: никаких сетевых запросов | Tamamen çevrimdışı: ağ isteği yok | Volledig offline: geen netwerkverzoeken | Sepenuhnya offline: tanpa permintaan jaringan | Hoàn toàn ngoại tuyến: không có yêu cầu mạng | يعمل دون اتصال بالكامل: بلا أي طلبات شبكة
h_shots | 截图 | スクリーンショット | 스크린샷 | Capturas de pantalla | Captures d'écran | Screenshots | Capturas de tela | Schermate | Скриншоты | Ekran görüntüleri | Schermafbeeldingen | Tangkapan layar | Ảnh chụp màn hình | لقطات الشاشة
h_build | 构建 | ビルド | 빌드 | Compilación | Compilation | Build | Compilação | Compilazione | Сборка | Derleme | Bouwen | Membangun | Xây dựng | البناء
build_note | 需要 macOS 14 及以上、Xcode 16 及以上。 | macOS 14 以降と Xcode 16 以降が必要です。 | macOS 14 이상과 Xcode 16 이상이 필요합니다. | Requiere macOS 14 o posterior y Xcode 16 o posterior. | Nécessite macOS 14+ et Xcode 16+. | Erfordert macOS 14+ und Xcode 16+. | Requer macOS 14+ e Xcode 16+. | Richiede macOS 14+ e Xcode 16+. | Требуются macOS 14+ и Xcode 16+. | macOS 14+ ve Xcode 16+ gerekir. | Vereist macOS 14+ en Xcode 16+. | Memerlukan macOS 14+ dan Xcode 16+. | Yêu cầu macOS 14+ và Xcode 16+. | يتطلب macOS 14 أو أحدث وXcode 16 أو أحدث.
h_license | 许可证 | ライセンス | 라이선스 | Licencia | Licence | Lizenz | Licença | Licenza | Лицензия | Lisans | Licentie | Lisensi | Giấy phép | الترخيص
license_note | 以 MIT 许可证发布；内置的 Mermaid、KaTeX 与 highlight.js 保留各自的许可证。 | MIT ライセンスで公開しています。同梱の Mermaid、KaTeX、highlight.js はそれぞれ独自のライセンスに従います。 | MIT 라이선스로 배포됩니다. 포함된 Mermaid, KaTeX, highlight.js는 각자의 라이선스를 따릅니다. | Publicado bajo la licencia MIT. Mermaid, KaTeX y highlight.js, incluidos en el paquete, conservan sus propias licencias. | Publié sous licence MIT. Mermaid, KaTeX et highlight.js, inclus dans l'app, conservent leurs propres licences. | Veröffentlicht unter der MIT-Lizenz. Die mitgelieferten Bibliotheken Mermaid, KaTeX und highlight.js behalten ihre eigenen Lizenzen. | Publicado sob a licença MIT. Mermaid, KaTeX e highlight.js, incluídos no pacote, mantêm suas próprias licenças. | Rilasciato con licenza MIT. Mermaid, KaTeX e highlight.js, inclusi nel pacchetto, mantengono le proprie licenze. | Распространяется по лицензии MIT. Встроенные Mermaid, KaTeX и highlight.js сохраняют собственные лицензии. | MIT lisansı altında yayımlanmıştır. Pakete dahil Mermaid, KaTeX ve highlight.js kendi lisanslarını korur. | Uitgebracht onder de MIT-licentie. De meegeleverde Mermaid, KaTeX en highlight.js behouden hun eigen licenties. | Dirilis di bawah lisensi MIT. Mermaid, KaTeX, dan highlight.js yang disertakan tetap memakai lisensinya masing-masing. | Phát hành theo giấy phép MIT. Mermaid, KaTeX và highlight.js đi kèm vẫn giữ giấy phép riêng của chúng. | صدر بموجب ترخيص MIT. وتحتفظ مكتبات Mermaid وKaTeX وhighlight.js المضمّنة بتراخيصها الخاصة.
h_docs | 完整文档 | 詳細ドキュメント | 전체 문서 | Documentación completa | Documentation complète | Vollständige Dokumentation | Documentação completa | Documentazione completa | Полная документация | Tam belgeler | Volledige documentatie | Dokumentasi lengkap | Tài liệu đầy đủ | الوثائق الكاملة
"""
rows = {}
for line in T.strip().splitlines():
    k, *v = [x.strip() for x in line.split(" | ")]
    assert len(v) == len(L), (k, len(v))
    rows[k] = dict(zip(L, v))

SHOTS = [("reader-light","MDRead light"),("reader-dark","MDRead dark"),("math-light","KaTeX"),
         ("settings-general","Settings"),("settings-reading","Settings"),("quicklook-math","Quick Look")]

def switcher(prefix_docs, prefix_root):
    """Language links. prefix_docs: path to docs/ from here; prefix_root: path to repo root."""
    out = []
    for code in ["zh-Hant","en"] + L:
        if code == "zh-Hant": href = f"{prefix_root}README.md"
        elif code == "en": href = f"{prefix_root}README.en.md"
        else: href = f"{prefix_docs}README.{code}.md"
        out.append(f"[{NAMES[code]}]({href})")
    return " · ".join(out)

def shots_md(prefix, width=None):
    return "\n\n".join(f"![{alt}]({prefix}assets/screens/{n}.png)" for n, alt in SHOTS)

def build():
    for lang in L:
        g = lambda k: rows[k][lang]
        feats = "\n".join(f"- {g(f'f{i}')}" for i in range(1, 12))
        body = f"""# MDRead

{switcher('', '../')}

{g('tagline')}

## {g('h_features')}

{feats}

## {g('h_shots')}

{shots_md('../')}

![{NAMES['ja']}](../assets/screens/lang-ja.png)

![{NAMES['ar']}](../assets/screens/lang-ar.png)

## {g('h_build')}

```bash
brew install xcodegen
./scripts/smoke.sh
```

{g('build_note')}

## {g('h_license')}

{g('license_note')} [LICENSE](../LICENSE) · [THIRD_PARTY_NOTICES](../Resources/vendor/THIRD_PARTY_NOTICES.md)

## {g('h_docs')}

[繁體中文](../README.md) · [English](../README.en.md)
"""
        if lang == "ar":
            body = body.replace("{switcher}", "")
            head, rest = body.split("\n\n", 2)[0], body.split("\n\n", 2)
            body = f"# MDRead\n\n{switcher('', '../')}\n\n<div dir=\"rtl\">\n\n{g('tagline')}\n\n## {g('h_features')}\n\n{feats}\n\n</div>\n\n## {g('h_shots')}\n\n{shots_md('../')}\n\n![{NAMES['ja']}](../assets/screens/lang-ja.png)\n\n![{NAMES['ar']}](../assets/screens/lang-ar.png)\n\n## {g('h_build')}\n\n```bash\nbrew install xcodegen\n./scripts/smoke.sh\n```\n\n{g('build_note')}\n\n## {g('h_license')}\n\n{g('license_note')} [LICENSE](../LICENSE) · [THIRD_PARTY_NOTICES](../Resources/vendor/THIRD_PARTY_NOTICES.md)\n\n## {g('h_docs')}\n\n[繁體中文](../README.md) · [English](../README.en.md)\n"
        (root/"docs"/f"README.{lang}.md").write_text(body, encoding="utf-8")
    print("generated", len(L))

    # root READMEs: one language switcher + screenshots section, replaced idempotently
    for name, heading in [("README.md","## 螢幕截圖"),("README.en.md","## Screenshots")]:
        p = root/name; s = p.read_text(encoding="utf-8")
        lines = s.split("\n")
        # line 3 is the 2-language switcher written earlier
        assert lines[0] == "# MDRead"
        start = 2
        end = start
        while lines[end].strip() and not lines[end].startswith("## "): end += 1
        sw = switcher("docs/", "")
        lines[start:end] = [sw]
        s = "\n".join(lines)
        if heading not in s:
            block = f"{heading}\n\n{shots_md('')}\n\n![{NAMES['zh-Hant']}](assets/screens/lang-zh-Hant.png)\n\n![{NAMES['ja']}](assets/screens/lang-ja.png)\n\n![{NAMES['ar']}](assets/screens/lang-ar.png)\n\n"
            marker = "## 為什麼做這個" if name == "README.md" else "## Why"
            assert marker in s, marker
            s = s.replace(marker, block + marker, 1)
        p.write_text(s, encoding="utf-8")
    print("roots updated")
build()
