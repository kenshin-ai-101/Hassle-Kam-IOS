/// 参考项目自带的英文文案（I18n.kt 的 MAP）。缺的几条按同一语气补上。
enum TranslationsEN {
    static let en: [String: String] = load()
    private static func load() -> [String: String] {
        var d: [String: String] = [:]
        for line in raw.split(separator: "\n") { let p = line.components(separatedBy: "\t"); if p.count == 2 { d[p[0].replacingOccurrences(of: "⏎", with: "\n")] = p[1].replacingOccurrences(of: "⏎", with: "\n") } }
        return d
    }
    private static let raw = #"""
    Thuật toán xử lý hình ảnh LUNA. 4I - LUNA AI	LUNA. 4I - LUNA AI Image Processing
    Tùy chỉnh thuật toán ảnh thường, LUNA AI HDR và xem cách xử lý ảnh	Customize Normal photo algorithm, LUNA AI HDR, and see how images are processed
    Thuật toán LUNA AI HDR	LUNA AI HDR Algorithm
    Tùy chọn phân tích HDR	HDR analysis options
    Tiêu chuẩn	Standard
    Nhẹ	Light
    Mạnh	Strong
    Nâng cao	Advanced
    Khử cháy sáng mạnh tay, cân bằng hài hòa vùng sáng gắt với môi trường xung quanh và giữ độ tương phản sâu.	Strong highlight recovery that balances harsh lights with the surroundings while keeping deep contrast.
    Ghép đa phơi sáng đa tầng V1: giữ rõ từng chi tiết vùng sáng gắt và mở sáng vùng tối mượt mà, không viền đen.	V1 multi-scale exposure fusion: preserves fine detail inside harsh highlights and smoothly lifts shadows with zero dark halos.
    Khử cháy sáng mạnh tay hơn, cân bằng hài hòa vùng sáng gắt với môi trường xung quanh theo mắt nhìn.	Stronger highlight recovery that harmonizes harsh bright areas with the surroundings as seen by the eye.
    Xử lý HDR tiêu chuẩn cho ra những bức ảnh tương phản sáng tối tuyệt vời.	Standard HDR processing delivers outstanding light-and-shadow contrast.
    Cho ra ảnh HDR chất lượng tốt với hiệu ứng ánh sáng phát sáng chân thực.	Produces high-quality HDR photos with a realistic, natural light-glow effect.
    Thuật toán HDR	HDR Algorithm
    Chọn lõi xử lí HDR để so sánh trực tiếp trên mọi chế độ chụp từ Thường đến 100MP.	Choose the HDR processing core to compare directly across all modes from Normal to 100MP.
    v3.3: viền ôm sát 1px (0% pixel vuông), khử viền tím, giấy trắng sạch không lốm đốm, căn chỉnh siêu mịn trên mọi chế độ đến 100MP.	v3.3: 1px edge-hugging (0% blocky pixels), magenta defringing, clean speckle-free white paper, sub-pixel alignment up to 100MP.
    Classic (v2.0): thuật toán tuyến tính đơn điệu cổ điển từ bản tham chiếu, nén sáng tự nhiên cho mọi chế độ từ Thường đến 100MP.	Classic (v2.0): classic strictly monotonic linear HDR from the reference build, natural highlight roll-off across Normal to 100MP.
    v3.3 (Mới)	v3.3 (New)
    Classic (v2.0)	Classic (v2.0)
    Nhấn: f/1.48–f/4 · Giữ: X2D II ↔ XPAN	Tap: f/1.48–f/4 · Hold: X2D II ↔ XPAN
    Nhấn giảm âm	Tap Volume Down
    Chụp ảnh	Shutter
    Nhấn 1 lần để chụp ảnh	Press once to take a photo
    Phân tích bố cục & màu AI	AI framing & color guidance
    Xoay vòng 4 nấc f/1.48 – f/4	Cycle 4 stops f/1.48 – f/4
    Nút AI	AI Button
    Thao tác nhanh	Quick actions
    1. Nhấn	1× Press
    2. Nhấn	2× Press
    Đổi lá khẩu	Switch aperture
    Giảm âm lượng	Volume Down
    Bấm giảm âm lượng để bật LUNA.FR	Press Volume Down to open LUNA.FR
    Người & Chân dung	People & Portrait
    Tòa nhà & Kiến trúc	Building & Architecture
    Chùa & Tháp cổ	Temple & Pagoda
    Cây cối & Tán lá	Trees & Foliage
    Phong cảnh & Bầu trời	Landscape & Sky
    Đường phố & Hành lang	Street & Corridor
    Vật tĩnh & Đồ vật	Still Life & Object
    Đồ ăn & Cà phê	Food & Coffee
    Hoa & Cận cảnh	Flower & Macro
    Thú cưng & Động vật	Pet & Animal
    Tối giản & Sáng tối	Minimal & Light-Shadow
    Giữ máy song song mặt bàn (góc flat-lay), lấy nét vào món chính	Keep phone parallel to the table (flat-lay), focus on the main dish
    Chụp góc nghiêng 45° để món ăn & đồ uống có chiều sâu hấp dẫn	Shoot at a 45° angle to give food & drinks appetizing depth
    Tiến gần hoặc dùng tele để xóa phông làm nổi bật cánh hoa	Move closer or use tele to blur the background and highlight petals
    Hạ thấp máy ngang tầm mắt thú cưng để bắt khoảnh khắc tự nhiên	Lower camera to your pet's eye level for a natural moment
    Hạ thấp góc máy hướng lên mái chùa/tháp, giữ trục đối xứng uy nghi	Lower the angle toward the temple/pagoda roof, keeping majestic symmetry
    Hạ thấp máy, hướng lên nhẹ để tòa nhà vươn cao sắc nét	Lower camera and tilt slightly up so the building rises sharply
    Giữ chắc tay & hạ nhẹ EV để đèn đêm rực nét không bị cháy sáng	Hold steady & lower EV slightly so night lights stay vivid without clipping
    Đặt chùa/tháp tại điểm 1/3, giữ trọn dáng mái cong & khoảng trời	Place temple/pagoda on thirds, preserving curved eaves & open sky
    Đặt tòa nhà tại điểm 1/3, giữ thẳng trục đứng kiến trúc	Place building on thirds, keeping vertical architecture lines straight
    Bố cục ẩm thực gọn sạch, đặt món chính nổi bật ở điểm 1/3	Clean food framing, placing the main dish cleanly on thirds
    Đặt bông hoa tại điểm 1/3, hậu cảnh dịu mắt làm nổi bật cánh hoa	Place flower on thirds with a soft background highlighting petals
    Đặt thú cưng tại điểm 1/3, chừa khoảng trống theo hướng nhìn	Place pet on thirds, leaving breathing space in its gaze direction
    Lùi ra xa 1–2 bước để lấy trọn dáng & không gian	Step back 1–2 paces to capture full posture & space
    Hạ máy ngang tầm mắt để góc chụp tự nhiên hơn	Lower camera to eye level for a natural perspective
    Nâng góc máy lên nhẹ 10–15° cho gương mặt thanh thoát	Raise camera slightly 10–15° for a flattering angle
    Tiến lại gần 1–2 bước để chủ thể nổi bật hơn	Step closer 1–2 paces so the subject stands out
    Nâng nhẹ góc máy hoặc đổi hướng né hậu cảnh rối	Raise angle slightly or shift to avoid busy background
    Giữ ngang tầm mắt, chừa khoảng thở trên đầu	Keep at eye level with balanced headroom above
    Lùi ra xa 1–2 bước để mở rộng bố cục	Step back 1–2 paces to open up the composition
    Tiến lại gần 2–3 bước để chủ thể rõ nét hơn	Step closer 2–3 paces for crisper subject detail
    Hạ thấp máy, hướng lên nhẹ để kiến trúc vươn cao	Lower camera & tilt up slightly to emphasize height
    Nâng góc máy lên nhẹ để mở rộng góc nhìn	Raise camera slightly to widen the perspective
    Chân dung đặt điểm 1/3, chừa khoảng thở trên đầu	Portrait on rule-of-thirds with balanced headroom
    Xóa phông nhẹ bằng tele, tách chủ thể khỏi nền rối	Soft telephoto separation isolates subject from clutter
    Lồng tiền cảnh mờ nhẹ, tạo chiều sâu chân dung	Soft foreground framing adds depth to the portrait
    Chân dung cân đối giữa khung, tập trung biểu cảm	Balanced centered portrait focused on expression
    Bắt trọn khoảnh khắc tự nhiên ở góc khung hình	Captures candid natural moment at the frame corner
    Chừa khoảng thở hướng nhìn, làm nổi bật chủ thể	Leaves looking room to let the subject stand out
    Tận dụng đường dẫn hướng ánh nhìn về chủ thể	Uses leading lines to draw eyes straight to subject
    Lùi ra xa hoặc mở rộng khung, tránh cắt đầu & tay chân	Step back or widen frame to avoid cropping head or limbs
    Biểu tượng ứng dụng	App Icon
    Quay lại	Back
    Áp dụng	Apply
    Đã đổi biểu tượng ứng dụng	App icon updated
    Vuốt ngang để chọn biểu tượng ứng dụng yêu thích cho mùa Giáng sinh.	Swipe sideways to pick your favorite Christmas Edition app icon.
    Có thể thay đổi lại bất cứ lúc nào trong phần Cài đặt.	You can change this anytime in Settings.
    Ứng dụng sẽ tự thoát sau khi đổi logo · Có thể thay đổi lại trong phần Cài đặt.	App will close briefly to update the icon · Change anytime in Settings.
    Đổi biểu tượng & Bắt đầu ›	Apply Icon & Start ›
    Chọn biểu tượng màn hình chính (ứng dụng sẽ tự thoát để cập nhật)	Choose home screen icon (app will close to apply)
    Mặc định	Default
    Mũ Noel	Santa Hat
    Tuyết phủ	Snow Frost
    LUNA. HDR: Bật	LUNA. HDR: On
    LUNA. HDR: Tự động	LUNA. HDR: Auto
    LUNA. HDR: Tắt	LUNA. HDR: Off
    AI HDR đa phơi sáng thế hệ mới	Next-Gen Multi-Exposure AI HDR
    Luôn tích hợp sẵn trên mọi chế độ chụp: tự phân tích ánh sáng và ghép đa phơi sáng theo dải, giữ rõ chi tiết bóng đèn/nguồn sáng gắt và chữ viết trên nền trắng, đồng thời giữ vùng tối thoáng sáng tự nhiên.	Always integrated across every shooting mode: analyzes lighting and merges multi-exposure strips to preserve harsh bulbs and crisp text on white paper while keeping shadows open and natural.
    AI HDR (LUNA.4I)	AI HDR (LUNA.4I)
    Luôn bật ghép đa phơi sáng AI HDR làm lõi xử lí trên mọi chế độ chụp: cứu chi tiết bóng đèn gắt, giữ chữ rõ nét trên nền trắng và vùng tối thoáng sáng tự nhiên.	Keeps multi-exposure AI HDR active as the core pipeline in all shooting modes: recovers bright bulbs, keeps text crisp on white paper, and preserves open natural shadows.
    LUNA.4I AI HDR tích hợp mọi chế độ	LUNA.4I AI HDR Across All Modes
    Ghép đa phơi sáng AI HDR luôn hoạt động trên cả XPAN & X2D II: giữ rõ bóng đèn gắt và nét chữ trên nền trắng, giảm tối bóng lan xung quanh cho ảnh sáng trong tự nhiên.	Multi-exposure AI HDR now runs across both XPAN & X2D II: preserves harsh lamp bulbs and crisp text on white backgrounds with reduced shadow spill for clean, airy images.
    Nhánh thông	Pine Holly
    Đèn vàng	Fairy Lights
    Đỏ Bắc Âu	Nordic Red
    Bông tuyết	Snowflake
    Khăn len	Wool Scarf
    Tuần lộc	Reindeer
    Sương giá	Ice Frost
    Nguyệt quế	Gold Wreath
    Độ phân giải cao 100MP nội suy trở lại	100MP Interpolated High-Res Returns
    Khôi phục chế độ chụp độ phân giải cao 100MP nội suy trên X2D II khung 4:3, giữ trọn chi tiết sắc nét khi phóng lớn.	Restores the 100MP interpolated high-resolution capture mode on X2D II 4:3, preserving crisp detail for large crops.
    Đáng chú ý	Highlights
    Hai điểm nhấn cốt lõi mới trên phiên bản 8.0 — xem trực tiếp cách hoạt động bên dưới.	Two core highlights of version 8.0 — see how they work below.
    Xem lại	Replay
    Trợ lý bố cục AI thời gian thực — nhận diện chủ thể, gợi ý góc chụp và cân bằng khung hình tự động.	Real-time AI composition assistant — detects subjects, suggests framing angles, and balances shots automatically.
    Giả lập lá khẩu	Aperture Starburst
    Hiệu ứng tia sao quang học 6–12 cánh theo khẩu độ f/1.8 – f/4, theo dõi mượt 60 FPS từ khung ngắm đến ảnh xuất.	Optical 6–12 point diffraction starburst across f/1.8–f/4, tracked smoothly at 60 FPS from viewfinder to final photo.
    Video giới thiệu · Sắp cập nhật	Intro video · Coming soon
    Tỉ lệ 16:9	16:9 Aspect Ratio
    100MP nội suy	100MP Interpolated
    Đang bật · 100MP nội suy	On · 100MP Interpolated
    Đang bật · Khung 16:9	On · 16:9 cinematic frame
    Tắt · Khung 4:3 mặc định	Off · Default 4:3 frame
    Đang mở rộng góc để đọc thêm chi tiết...	Widening lens to read more scene details...
    Đang lùi về 1× để đọc thêm chi tiết...	Stepping back to 1× to read more details...
    Bắt trọn điểm nhấn nổi bật ở góc khung hình	Lock onto the standout subject in the corner
    Bố cục hiện tại đã chuẩn	Composition is already spot-on
    Bố cục hiện tại đã chuẩn, có thể bấm chụp ngay	Composition is spot-on, ready to shoot now
    Chụp ảnh, tôi muốn chụp ảnh dọc	Shoot, I want portrait orientation
    Chụp ảnh, tôi muốn chụp ảnh ngang	Shoot, I want landscape orientation
    Góc chéo năng động, dẫn mắt theo đường nét	Dynamic diagonal angle with leading lines
    Hạ nhẹ EV -0.7 để giữ khối sáng tối & bóng ngược sáng	Lower EV -0.7 to preserve dramatic light-shadow & silhouette
    Đóng khung cột đôi hai bên, đặt chủ thể nổi bật ở giữa	Twin-pillar framing on both sides, subject centered
    Đóng khung mái hiên & tán lá, tạo chiều sâu đậm chất nghệ thuật	Eave & foliage framing for rich artistic depth
    Đóng khung tự nhiên (Frame-in-Frame), gom ánh nhìn vào chủ thể	Natural frame-in-frame, drawing eyes straight to subject
    Bố cục đường chéo giao cắt (X/V), tạo nhịp hình học sắc nét	Crossing X/V diagonals for sharp geometric rhythm
    Bố cục đường chéo năng động, chia mảng sáng tối có lực hút	Dynamic diagonal layout splitting light and shadow
    Đường dẫn hội tụ từ tiền cảnh, hút ánh nhìn thẳng vào chủ thể	Converging foreground leading lines pulling eyes to subject
    Bố cục tam giác vững chãi, tôn dáng chủ thể ở đỉnh trung tâm	Solid triangle composition anchoring subject at the apex
    Tương phản sáng tối rõ khối, nhấn bóng ngược sáng đầy cảm xúc	Bold chiaroscuro contrast highlighting emotive silhouettes
    Đa lớp tiền-trung-hậu cảnh, hòa sắc ấm lạnh tạo chiều sâu	Multi-layer depth with warm-cool color harmony
    Tĩnh vật & Đồ vật	Still Life & Objects
    Giữ máy song song mặt phẳng (góc chụp từ trên xuống)	Hold camera parallel to surface (top-down flat-lay)
    Thu gọn góc hoặc dọn bớt chi tiết thừa quanh vật thể	Tighten framing or clear clutter around the object
    Lấy nét chuẩn vào vật thể, giữ góc máy ổn định	Lock focus on the object and keep camera steady
    Đặt vật thể tại điểm 1/3, bố cục tĩnh vật gọn sạch	Place object on rule-of-thirds for a clean still life
    Cận cảnh tách vật thể, loại bỏ chi tiết thừa xung quanh	Close-up object isolation, removing surrounding clutter
    Tĩnh vật cân đối giữa khung, làm nổi bật hình khối & chi tiết	Centered still life highlighting shape and fine texture
    Góc chụp tối giản, chừa khoảng trống làm nổi bật vật thể	Minimalist angle with clean negative space around object
    Khoảng trống tối giản, làm nổi bật chủ thể	Minimalist negative space highlighting the subject
    Khung trắng đầy đặn hòa đỏ góc dưới trái & xanh lá góc trên phải, tên máy cơ học.	Full white frame blended with red bottom-left & green top-right glow, mechanical camera font.
    Mở rộng khung hình để lấy trọn chủ thể	Zoom out to capture the full subject cleanly
    Noel Khung Sắc Màu	Noel Festive Frame
    Đã ở góc rộng nhất, hãy lùi nhẹ 1 bước	Already at widest lens, step back slightly
    LUNA. 4I Bố cục & Góc chụp đa hướng	LUNA. 4I Multi-Orientation Framing
    Phiên bản Giáng Sinh 8.0 Noel Edition	8.0 Noel Edition Holiday Release
    Màn khởi động Noel mới kèm logo Yume. phát sáng đỏ, tuyết rơi tương tác nghiêng máy và 5 khung ảnh Giáng Sinh.	New holiday launch intro with glowing red Yume. logo, tilt-reactive falling snow, and 5 Christmas photo frames.
    Chùm tia khẩu quang học 60 FPS	60 FPS Optical Aperture Starburst
    4 nấc khẩu f/1.48–f/4 trên X2D II & XPAN, pop-up cam đàn hồi, AI PeakLightNet v3.3 chống nhấp nháy và PSF nhiễu xạ tự nhiên.	4 stops (f/1.48–f/4) on X2D II & XPAN, bouncy orange pop-up, flicker-free PeakLightNet v3.3 AI, and natural diffraction PSF.
    LUNA.FR Bố cục & Gợi ý màu AI	LUNA.FR Framing & AI Color Advisor
    Nhận diện cảnh ngang/dọc, hướng dẫn xoay góc chụp, gợi ý màu Vivo Zeiss trong trẻo cho chân dung và nút tích ✓ xác nhận.	Detects landscape/portrait scenes, guides camera rotation, suggests clean Vivo Zeiss portrait tones, and adds a ✓ confirm toggle.
    LUNA Zoom SR & Khử nhiễu vùng tối AI	LUNA Zoom SR & Shadow AI Denoise
    Siêu phân giải khử vỡ hạt offline khi zoom số ≥ 1.45× và khử nhiễu chọn lọc chỉ trên vùng tối, giữ nguyên chi tiết vùng sáng.	Offline neural super-resolution for ≥ 1.45× digital zoom and shadow-only AI denoising that keeps bright highlights untouched.
    X2D II khung 16:9 & Thân máy Xanh rêu	X2D II 16:9 Frame & Moss Green Body
    Thêm tỷ lệ điện ảnh 16:9, bảng màu thân máy Xanh rêu, nút nguồn phát sóng tín hiệu và căn chuẩn tâm logo khởi động.	Adds cinematic 16:9 aspect ratio, Moss Green body theme, pulsing X2D II power beacon, and centered H & HASSELBLAD boot logo.
    Thước thủy bình phần cứng siêu ổn định	Rock-Solid Hardware Spirit Level
    Khôi phục thước cân bằng XPAN, chuyển sang gia tốc kế phần cứng kèm tự phục hồi cảm biến, không còn bị đứng ở XPAN & X2D II.	Restores the XPAN level bar, switches to hardware accelerometer with auto-recovery watchdog, eliminating freezes on XPAN & X2D II.
    Tối ưu chuyên sâu Camera2 OPPO & Samsung	Deep OPPO & Samsung Camera2 Fixes
    Hồ sơ OemCameraProfile riêng lọc ID khóa, chống treo khi mở phiên & chụp trên ColorOS/OneUI, giữ nguyên luồng gốc Xiaomi/Vivo.	Dedicated OemCameraProfile filters locked IDs and prevents session/capture hangs on ColorOS & OneUI while keeping Xiaomi/Vivo untouched.
    Cộng đồng & Trải nghiệm hoàn thiện	Community Hub & Polished Experience
    Tích hợp mục Cộng đồng trong Cài đặt, làm mới Tour tính năng & Có gì mới phong cách Yume. cùng trọn bộ 12 ngôn ngữ.	Adds the Community screen in Settings, refreshes the Yume.-style Feature Tour & What's New, and completes full 12-language localization.
    Nhận diện cảnh ngang/dọc trên X2D II, hướng dẫn xoay góc chụp và luôn hiển thị sẵn nút kích hoạt.	Detects landscape/portrait scenes on X2D II, guides camera rotation, and keeps the trigger ready on screen.
    Gợi ý màu AI chủ động & tối ưu chân dung	Manual AI Color Confirm & Portrait Tuning
    Ưu tiên màu Vivo Zeiss trong trẻo cho chân dung, hạn chế Leica M9 và thêm nút tích ✓ xác nhận đổi màu.	Prioritizes crisp Vivo Zeiss tones for portraits, reduces Leica M9 bias, and adds a ✓ button to confirm color.
    Logo khởi động Yume. phát sáng đỏ	Glowing Red Yume. Launch Logo
    Làm mới chữ viết tay Yume. đồng bộ phong cách Luna cùng hiệu ứng ánh sáng đỏ lan tỏa mượt mà.	Refreshed handwritten Yume. script matching Luna with a smooth ambient red glow effect.
    Nút nguồn X2D II phát sóng & căn tâm khởi động	X2D II Power Beacon & Centered Boot
    Thêm hiệu ứng sóng tín hiệu quanh nút nguồn X2D II và căn chuẩn tâm hoạt ảnh logo H & HASSELBLAD.	Adds pulsing signal waves around the X2D II power button and precisely centers the H & HASSELBLAD boot animation.
    Thước thủy lực XPAN & bố cục gọn gàng	XPAN Spirit Level & Cleaner Layout
    Khôi phục thước cân bằng trực tiếp trên XPAN, dời nút LUNA. 4I X2D II và bỏ thanh đếm ngược thừa.	Restores the live spirit level on XPAN, repositions the X2D II LUNA. 4I button, and removes the extra timer pill.
    Tối ưu hiệu năng & ổn định hệ thống	Performance & System Stability
    Cải thiện độ mượt kính ngắm, tốc độ phản hồi cảm biến và độ ổn định khi chuyển đổi thân máy.	Improves viewfinder smoothness, sensor responsiveness, and stability when switching camera bodies.
    Kiểm tra cập nhật	Check for updates
    Kiểm tra bản phát hành mới nhất từ GitHub	Check for the latest release on GitHub
    Đang kiểm tra cập nhật…	Checking for updates…
    Có bản cập nhật mới	New update available
    Cập nhật ngay	Update now
    Để sau	Later
    Bạn đang dùng phiên bản mới nhất	You're already on the latest version
    Không thể kiểm tra cập nhật lúc này	Couldn't check for updates right now
    Đã có bản phát hành mới trên GitHub.	A new release is available on GitHub.
    Panorama XPAN	XPAN Panorama
    Full cảm biến 65:24	Full Sensor 65:24
    Panorama XPAN chỉ khả dụng ở chế độ XPAN	XPAN Panorama is only available in XPAN mode
    Panorama XPAN bật · full cảm biến 65:24 (thử nghiệm)	XPAN Panorama ON · Full Sensor 65:24 (Experimental)
    Đã tắt Panorama XPAN	XPAN Panorama OFF
    Nhấn chụp rồi lia sang trái hoặc phải	Tap shutter, then pan left or right
    Lia chậm sang trái hoặc phải	Pan slowly left or right
    Giữ máy thẳng ngang	Keep camera level
    Tiếp tục lia sang phải ({0}/{1})	Keep panning right ({0}/{1})
    Tiếp tục lia sang trái ({0}/{1})	Keep panning left ({0}/{1})
    Đã dừng Panorama: máy bị lệch lên/xuống quá mức	Panorama stopped: excessive vertical tilt
    Đã dừng Panorama: đổi hướng đột ngột	Panorama stopped: sudden direction reversal
    Đã hủy Panorama	Panorama cancelled
    Đang ghép phần đã chụp	Stitching captured frames
    Đang ghép Panorama LUNA. 4I...	Stitching LUNA. 4I Panorama...
    Đã lưu Panorama XPAN siêu điểm ảnh	Saved Super-Resolution XPAN Panorama
    Lỗi ghép Panorama: {0}	Panorama stitch failed: {0}
    Bắt đầu chụp ›	Start Shooting ›
    Dùng tay để xóa tuyết	Swipe with your finger to clear snow
    Thuật toán LUNA. 4I mới	New LUNA. 4I Engine
    Tinh chỉnh chất lượng hình ảnh và tích hợp AI xử lý màu sắc.	Refined image quality with integrated AI color processing.
    QR nhóm & Ủng hộ ZaloPay	Community QR & ZaloPay Donate
    Thêm mã QR tham gia nhóm cập nhật và ủng hộ qua ZaloPay.	Added update group QR codes and ZaloPay developer support.
    Tích hợp bảo mật	Integrated Security
    Tăng cường lớp bảo mật tích hợp ngay trong ứng dụng.	Enhanced built-in application security layer.
    Kiểm tra ID cho mọi dòng máy	Camera ID Check for All Devices
    Tự động quét và nhận diện đầy đủ ID ống kính trên mọi thiết bị.	Automatically scans and detects all physical lens IDs on any device.
    Panorama siêu điểm ảnh (Thử nghiệm)	Super-Resolution Panorama (Experimental)
    Khai thác toàn bộ cảm biến cho ảnh Panorama độ phân giải cao.	Uses the full sensor area for ultra-high-resolution Panorama shots.
    Giao diện chụp HQ X2D	X2D HQ Capture UI
    Thiết kế lại trải nghiệm chụp HQ đồng bộ với thân máy X2D II.	Redesigned HQ capture experience tailored to the X2D II body.
    Chạm để đo sáng	Tap to Meter
    Chạm trực tiếp vào khung ngắm để đo sáng và cân bằng phơi sáng tức thì.	Tap anywhere in the viewfinder for instant exposure metering.
    Phản hồi tức thì bằng ISP phần cứng máy, chụp liên tiếp mượt mà.	Instant response via device hardware ISP for smooth rapid shots.
    Animation khởi động	Launch Intro Animation
    Hiệu ứng khởi động Yume. hoàn toàn mới kèm âm thanh và hướng dẫn tính năng.	All-new Yume. launch animation with studio audio and feature tour.
    Thêm ngôn ngữ	More Languages
    Mở rộng hỗ trợ đa ngôn ngữ ngay từ màn khởi động và trong Cài đặt.	Expanded multi-language support from onboarding and Settings.
    Xong	Done
    Chạm bất kỳ để tiếp tục ›	Tap anywhere to continue ›
    Tiếp tục ›	Continue ›
    Panorama chuẩn tuyệt tác Hasselblad	Signature Hasselblad Masterpiece Panorama
    Khung hình 4:3 kinh điển — giàu chiều sâu và chất liệu	Classic 4:3 Medium Format — Rich Depth & Texture
    5 chế độ chụp cho mọi tình huống	5 Capture Modes for Every Scene
    Chụp nhanh	Fast Mode
    Bấm là chụp tức thì, gần như không độ trễ để bắt trọn khoảnh khắc chuyển động.	Instant zero-lag shutter to freeze fast-moving moments effortlessly.
    Chế độ thường	Normal Mode
    Cân bằng tốc độ và chất lượng nhờ LUNA.4I, tối ưu ánh sáng và màu sắc hằng ngày.	Balances speed and quality with LUNA.4I, optimizing daily light and color.
    Chế độ HQ	HQ Mode
    Ghép đa khung thông minh giúp khử nhiễu sạch và giữ chi tiết sắc nét hơn.	Smart multi-frame fusion removes noise cleanly while keeping crisp detail.
    HQ RAW	HQ RAW
    Xử lý từ dữ liệu thô cảm biến, bảo toàn dải tương phản rộng và chiều sâu màu tối đa.	Processes raw sensor data directly for maximum dynamic range and color depth.
    Chế độ UP	UP Mode
    Tăng cường độ phân giải và chi tiết siêu mịn, rõ nét từng đường vân nhỏ.	Super-resolution boost for ultra-fine detail down to the smallest textures.
    Xử lý hình ảnh cùng với các bộ lọc màu AI	Image processing paired with AI Color Filters
    Đậm đà, sâu lắng, chất điện ảnh bụi bặm	Deep, rich, gritty cinematic film character
    Màu sắc chân thực sát với mắt nhìn thực tế	True-to-life color faithful to what your eyes see
    Rực rỡ hài hòa tùy biến theo môi trường	Balanced vibrance tuned to each scene
    Trải nghiệm thêm nhiều tính năng nữa ở trong ứng dụng.	Discover even more features inside the app.
    Chúc bạn có một trải nghiệm sử dụng tuyệt vời.	Wishing you a wonderful photography experience.
    Nhận cập nhật	Get updates
    Tham gia nhóm Zalo hoặc Telegram để nhận cập nhật mới nhất	Join our Zalo or Telegram group to get the latest updates
    Ủng hộ nhà phát triển	Support the developer
    Chọn chế độ	Choose mode
    Ngôn ngữ	Language
    Tự động	Auto
    Lựa chọn	Choose
    Chọn ngôn ngữ	Choose language
    Đóng	Close
    Tự động: theo ngôn ngữ của máy (hỗ trợ 11 ngôn ngữ).	Auto: follows the phone's language (12 languages supported).
    Cài đặt	Settings
    Camera tạm dừng khi mở cài đặt để tiết kiệm pin	The camera pauses while Settings is open to save battery
    CHỤP & LƯU ẢNH	SHOOTING & SAVING
    ĐIỀU KHIỂN & ÂM THANH	CONTROLS & SOUND
    KHUNG ẢNH	PHOTO FRAME
    THIẾT BỊ	DEVICE
    HIỆU ỨNG CHUYỂN CẢNH	TRANSITION EFFECT
    Hiệu ứng chuyển cảnh	Transition effect
    Đóng màn chập	Shutter close
    Thuật toán xử lí hình ảnh LUNA.4I mới	New LUNA.4I image processing algorithm
    Thuật toán ảnh thường (LUNA.4I)	Normal photo engine (LUNA.4I)
    Lưu thêm file RAW (DNG)	Also save a RAW file (DNG)
    App xử lí ảnh thường	App processes normal photos
    UP: máy xử lí ảnh	UP: device processes photos
    Thiếu sáng: máy xử lí (chế độ đêm của máy)	Low light: device processing (device night mode)
    Logo LUNA trên ảnh HQ	LUNA logo on HQ photos
    Giữ ảnh gốc full-frame	Keep full-frame original
    Ảnh tự lưu sau khi chụp	Photos saved after shooting
    Phím âm lượng để chụp	Volume keys to shoot
    Âm thanh màn trập cổ điển	Classic shutter sound
    Tiếng “tách” khi lấy nét xong	“Click” when focus locks
    Im lặng theo chế độ máy	Respect silent mode
    Tên máy trên khung ảnh	Device name on the frame
    Bánh xe trên tay cầm: lấy nét tay	Grip wheel: manual focus
    Màu thân máy: xanh rêu	Body colour: moss green
    Thông tin ống kính	Lens info
    Có gì mới	What's new
    Đã hiểu	Got it
    Giữ phím giảm âm	Hold Volume Down
    Giữ phím tăng âm	Hold Volume Up
    Chuyển giao diện X2D II ↔ XPAN	Switch X2D II ↔ XPAN interface
    Tăng âm lượng	Volume Up
    Bộ lọc	Filter
    Chỉnh sửa	Edit
    Đặt lại	Reset
    +  Lưu thành bộ lọc	+  Save as filter
    MÁY ẢNH	CAMERA
    MÀU SẮC	COLOUR
    Tốc độ (S)	Shutter (S)
    Cân bằng trắng (WB)	White balance (WB)
    Lấy nét (AF / MF)	Focus (AF / MF)
    Tương phản	Contrast
    Lạnh ↔ Ấm	Cool ↔ Warm
    Lục lam ↔ Đỏ sậm	Cyan ↔ Magenta
    Bão hoà	Saturation
    Sắc nét (áp dụng khi chụp)	Sharpness (applied at capture)
    Gốc	Original
    Tự nhiên	Natural
    Chân dung	Portrait
    Phong cảnh	Landscape
    Đen trắng	B&W
    Trong trẻo	Clear
    Của tôi	Mine
    CÓ SẴN	BUILT-IN
    CỦA TÔI	MINE
    MẶC ĐỊNH	DEFAULT
    LUT CỦA TÔI	MY LUTS
    Không LUT	No LUT
    Tắt LUT	LUT off
    + Thêm LUT	+ Add LUT
    Khung ảnh	Photo frame
    Hiệu ứng chụp và âm thanh	Capture effect & sound
    Siêu nhanh · ISP máy	Ultra-fast · Device ISP
    Đã tắt Chụp nhanh	Fast Mode off
    Phơi sáng kép	Double exposure
    Thiếu sáng	Low light
    Phơi sáng lâu	Long exposure
    Hẹn giờ	Timer
    Lưới bố cục	Composition grid
    Âm thanh chụp	Shutter sound
    Hiệu ứng chụp	Capture effect
    Dấu chìm	Watermark
    Thư viện	Gallery
    Bật	On
    Tắt	Off
    Lưu	Save
    Huỷ	Cancel
    Xoá	Delete
    Đổi tên	Rename
    Hoàn tất	Done
    Dừng	Stop
    Đã hủy chụp	Capture cancelled
    Đủ Sáng	Bright
    Sáng vừa	Balanced
    Thiếu sáng nhẹ	Low Light
    Tối	Dark
    Sáng	Light
    Nhạt	Pale
    Đậm	Deep
    Đang xử lí {0}%	Processing {0}%
    Đang chụp {0}/{1}	Shooting {0}/{1}
    Đang xử lí	Processing
    Đang xử lí ảnh	Processing photo
    Chuẩn bị	Preparing
    Đang lấy nét…	Focusing…
    Đang dừng…	Stopping…
    Ghép các khung	Merging frames
    Cân sáng và màu	Balancing light and colour
    Khử nhiễu, giữ chi tiết	Denoising, keeping detail
    Làm nét	Sharpening
    giây	sec
    Đèn dây tóc	Tungsten
    Huỳnh quang	Fluorescent
    Huỳnh quang ấm	Warm fluorescent
    Nắng	Sunny
    Trời mây	Cloudy
    Hoàng hôn	Sunset
    Bóng râm	Shade
    Cần cấp quyền Camera để sử dụng Hassle Kam.	Camera permission is required to use Hassle Kam.
    Flash: tắt	Flash: off
    Flash: bật (đèn chớp khi chụp)	Flash: on (fires when shooting)
    Flash: luôn bật (đèn sáng liên tục)	Flash: always on (continuous light)
    Ảnh không khung	Photo without frame
    Ảnh có khung	Photo with frame
    Lưu ảnh khung	Save framed photo
    Cổ điển	Classic
    Dải thông số	Info strip
    Logo + tên máy	Logo + device name
    Chỉ logo	Logo only
    Nền màu ảnh	Photo-colour background
    Quay lại giao diện XPAN	Back to the XPAN interface
    Giao diện Hasselblad X2D II	Hasselblad X2D II interface
    Màn chập	Shutter curtain
    Rửa film	Film wash
    Chụp thất bại	Capture failed
    Đang chụp, thử lại sau giây lát	Shooting, try again in a moment
    Cảm biến 	Sensor 
    HQ (độ phân giải tối đa): 	HQ (maximum resolution): 
    (chế độ tối đa)	(maximum mode)
    (danh sách độ phân giải cao)	(high-resolution list)
    · Mở: 	· Open: 
    — lần sau sẽ dùng LUNA Night của app	— next time the app's LUNA Night will be used
    Burst 4–5 khung: tắt ANR phần cứng và luôn ghép đa khung ở mọi mức sáng, dùng được mọi ống kính.	4–5 Frame Burst: disables hardware ANR and always merges multi-frame at all light levels on any lens.
    Bật công tắc để chụp ra ảnh có khung + dấu chìm, tắt để chỉ lưu ảnh sạch. Chọn kiểu khung bên dưới.	Turn on to shoot framed photos with a watermark; turn off to save clean photos only. Pick a frame style below.
    Bật · chờ ảnh thứ hai	On · waiting for the second shot
    Bật · chụp ảnh thứ nhất	On · take the first shot
    Bật: chụp thiếu sáng bằng chế độ đêm / AI của chính máy (màu và độ sạch giống app camera gốc) nếu hãng máy cho app ngoài dùng; chỉ ra 1 ảnh, bỏ qua ghép LUNA. Máy không hỗ trợ thì tự dùng LUNA Night.	On: shoots low light with the device's own night / AI mode (colour and cleanliness like the stock camera app) if the manufacturer allows third-party apps; outputs a single photo and skips LUNA merging. If unsupported, the app's LUNA Night is used automatically.
    Bỏ qua: 	Skipped:
    Bộ lọc có sẵn không đổi tên được. Bấm nút Chỉnh sửa rồi "Lưu thành bộ lọc" để tạo bộ lọc riêng.	Built-in filters can't be renamed. Tap Edit then "Save as filter" to create your own.
    Bộ lọc {0}	Filter {0}
    Bộ màu AI LUNA. 4I linh hoạt	Flexible LUNA. 4I AI Color styles
    Camera ID hệ thống: 	System camera IDs:
    Camera bị ngắt	Camera disconnected
    Chưa có ảnh nào, và không mở được ứng dụng Thư viện	No photos yet, and the Gallery app couldn't be opened
    Chạm để xem LUNA. 4I giúp cải thiện ảnh như thế nào	Tap to see how LUNA. 4I improves your photos
    Chạm để xem thông số các camera sau của máy.	Tap to see the specs of the phone's rear cameras.
    Chế độ đêm của máy không chụp được	The device's night mode couldn't capture
    Chế độ đêm của máy không trả ảnh (quá giờ)	The device's night mode returned no photo (timed out)
    Chế độ đêm của máy lỗi ({0}): đã chuyển về LUNA Night của app, hãy chụp lại	The device's night mode failed ({0}): switched to the app's LUNA Night, please shoot again
    Chỉ có ở giao diện 4:3 (menu nút XPAN ▸ 4:3). Bật: vuốt bánh xe sang phải / trái để lấy nét tay (vuốt sang trái hết cỡ để về tự động lấy nét). Tắt: vuốt bánh xe để chỉnh EV (phải = sáng hơn).	Only in the 4:3 interface (XPAN button menu ▸ 4:3). On: swipe the wheel right / left to focus manually (swipe fully left to return to autofocus). Off: swipe the wheel to adjust EV (right = brighter).
    Chỉ hoạt động nếu ống kính hỗ trợ RAW. Tốn thêm dung lượng.	Only works if the lens supports RAW. Uses extra storage.
    Chỉ hỗ trợ LUT 3D (LUT_3D_SIZE), không hỗ trợ LUT 1D	Only 3D LUTs (LUT_3D_SIZE) are supported, not 1D LUTs
    Chỉ áp dụng ở chế độ UP. Bật: ghép các khung đã qua khử nhiễu/làm nét của máy (làm nét sau ghép nhẹ hơn). Tắt: ghép khung thô, app tự xử lí.	Only applies in UP mode. On: merges frames already denoised/sharpened by the device (lighter sharpening after merging). Off: merges raw frames and the app processes them.
    Chỉ ảnh đã cắt 65:24, sạch, không chữ.	Only the 65:24 crop, clean, no text.
    Chọn 1 kiểu — chạm vào hình để đổi	Choose one style — tap the picture to change
    Chọn Tự động hoặc thử từng phương án để so sánh (gắn hậu tố _EXT / _RAW1X / _BURST).	Use Auto or pick a pipeline manually to compare (appends _EXT / _RAW1X / _BURST).
    Chọn cách máy phản hồi và tiếng chụp khi bấm chụp.	Choose how the camera responds and sounds when you shoot.
    Chụp ngay, màn hình nháy đen một phát kèm tiếng. Bấm liên tiếp được, không chờ.	Shoots instantly, the screen flashes black once with a sound. You can shoot continuously without waiting.
    Chụp nhanh bật: ưu tiên tốc độ tối đa · dùng ISP của máy	Fast Mode on: maximum shutter speed · using device ISP
    Cân bằng ánh sáng theo môi trường	Smart lighting balance
    Cần gạt · tối đa 10s	Lever · up to 10s
    Da đào, mềm	Peachy, soft
    Dải trắng mỏng, thông số bên phải.	Thin white strip, details on the right.
    Dấu chìm (ảnh có khung)	Watermark (framed photo)
    Dấu chìm: {0}	Watermark: {0}
    Extensions không chụp được trên ống kính này — đã chuyển về LUNA.4I	Extensions failed on this lens — switched back to LUNA.4I
    Extensions: gọi thẳng lõi MFNR + HDR chính hãng của máy (nhanh, sạch như app gốc nếu máy mở).	Extensions: uses the OEM MFNR + HDR pipeline directly (fast and clean like stock if supported).
    File LUT có số không hợp lệ	LUT file contains an invalid number
    File quá lớn (tối đa 25 MB)	File too large (max 25 MB)
    Ghi đè bằng chỉnh sửa hiện tại	Overwrite with current edits
    Ghép LUNA.4I không thành công — đã lưu ảnh 1 khung	LUNA.4I merge failed — saved the single frame
    Ghép không thành công (lỗi căn chỉnh hoặc thiếu bộ nhớ) — đã lưu ảnh 1 khung	Merge failed (alignment error or not enough memory) — saved a 1-frame photo
    Ghép không thành công: chỉ nhận được 1 khung — đã lưu ảnh thường	Merge failed: only 1 frame received — saved a normal photo
    Giả lập máy ảnh	Camera simulation
    Giả lập máy ảnh: tiếng cửa trập hoặc màn chập theo hiệu ứng đã chọn. Oppo shutter: một tiếng chụp chung cho mọi hiệu ứng.	Camera simulation: shutter or curtain sound matching the selected effect. Oppo shutter: one shared shutter sound for every effect.
    Giảm nhiễu hạt nhưng không làm bệt ảnh	Cleaner photos without losing detail
    Giữ chắc máy hoặc đặt lên chân máy · bấm nút chụp để dừng sớm	Hold steady or use a tripod · tap the shutter to stop early
    Giữ điện thoại ổn định · bấm nút chụp để dừng	Hold the phone steady · tap the shutter to stop
    HASSELBLAD giữa, thông số dưới.	HASSELBLAD in the middle, details below.
    HQ RAW không dùng được (máy chưa cho đủ dữ liệu RAW) — đã ghép bằng ảnh JPEG	HQ RAW unavailable (the device didn't provide enough RAW data) — merged from JPEG frames
    Hiện ở dòng thông số của ảnh có khung. Để trống sẽ dùng tên mặc định.	Shown on the details line of framed photos. Leave empty to use the default name.
    Hiệu ứng chụp: {0}	Capture effect: {0}
    Hoạt động mượt mà trên cả ảnh thường, ảnh chất lượng cao (HQ / UP) lẫn chế độ chụp nhanh để bạn bấm là có ảnh đẹp.	Runs smoothly across Standard, High Quality (HQ / UP), and Fast capture modes so great photos are ready right away.
    Hãy chọn bộ lọc này trước, chỉnh sửa rồi mới ghi đè.	Select this filter first, edit it, then overwrite.
    Hẹn giờ: giữ cán gạt xoay lên để lên dây (tối đa 10s), bấm trục để bắt đầu	Timer: raise the lever to wind it up (max 10s), press the axis to start
    ID ẩn hướng 270° (nghi camera trước/phụ)	hidden ID facing 270° (suspected front/aux camera)
    ID ẩn không hỗ trợ chụp thường	hidden ID lacks standard capture support
    ID ẩn kích thước cảm biến ảo quá nhỏ	hidden ID virtual sensor size too small
    ID ẩn tiêu cự bất thường ({0}mm)	hidden ID unusual focal length ({0}mm)
    In chữ LUNA ở góc trên-trái ảnh chất lượng cao, nằm trong ảnh với mọi kiểu khung.	Prints the LUNA wordmark at the top-left of high-quality photos, inside the image for every frame style.
    Không có khung nào để ghép	No frames to merge
    Không có khung ảnh để ghép Panorama	No frames to stitch
    Không có ảnh thứ nhất — đã lưu ảnh thứ hai	First shot missing — saved the second shot
    Không lưu được ảnh khung: {0}	Couldn't save the framed photo: {0}
    Không mở được bộ chọn file	Couldn't open the file picker
    Không mở được camera {0} (lỗi {1})	Can't open camera {0} (error {1})
    Không mở được camera {0}: {1}	Can't open camera {0}: {1}
    Không mở được ảnh	Couldn't open the photo
    Không mở được ống kính {0}	Can't open lens {0}
    Không mở được ứng dụng Thư viện	Couldn't open the Gallery app
    Không nhận được khung nào khi chụp thiếu sáng	No frames received during Low light capture
    Không phải file LUT .cube	Not a .cube LUT file
    Không thêm được LUT: {0}	Couldn't add LUT: {0}
    Không thể chụp Extensions: {0}	Extensions capture failed: {0}
    Không thể chụp thiếu sáng: {0}	Can't shoot Low light: {0}
    Không thể chụp: {0}	Can't capture: {0}
    Không tìm thấy camera sau trên thiết bị	No rear camera found on this device
    Không tạo được file trong thư viện	Couldn't create the file in the gallery
    Không tạo được phiên camera cho ống kính {0}	Can't create camera session for lens {0}
    Không tạo được ảnh khung	Couldn't create the framed photo
    Không đọc được file	Couldn't read the file
    Không đọc được khung	Couldn't read the frame
    Không đọc được khung Panorama	Failed to decode Panorama frame
    Không đọc được khung đầu	Couldn't read the first frame
    Không đọc được ảnh gốc	Couldn't read the original photo
    Không đọc được ảnh thứ nhất	Couldn't read the first shot
    Không đọc được ảnh từ chế độ đêm của máy	Couldn't read the photo from the device's night mode
    Không đủ khung căn chỉnh được cho vệt sáng	Not enough frames could be aligned for light trails
    Không đủ khung hợp lệ để ghép Panorama	Not enough aligned frames for Panorama
    Kiểu hiệu ứng khi đổi ống kính (góc rộng / 1× / tele).	Effect shown when switching lenses (wide / 1× / tele).
    Kích thước LUT không hợp lệ ({0})	Invalid LUT size ({0})
    LUNA Night: ghép {0} khung, bỏ {1} · mỗi khung {2} · ISO {3}⏎	LUNA Night: merged {0} frames, dropped {1} · each frame {2} · ISO {3}⏎
    LUNA. 4I là bộ xử lí ảnh thế hệ mới của Hassle Kam., giúp ảnh chụp sạch hơn, rõ nét tự nhiên và có màu sắc giàu cảm xúc mà vẫn giữ tốc độ chụp nhanh.	LUNA. 4I is Hassle Kam.'s next-generation photo engine, delivering cleaner photos, natural clarity, and rich color while keeping capture fast.
    LUT có nhiều dữ liệu hơn khai báo	LUT has more data than declared
    LUT thiếu dữ liệu ({0}/{1} điểm)	LUT is missing data ({0}/{1} points)
    Live Art bật · đã tắt {0}	Live Art on · turned off {0}
    Live Art không có trong ảnh này: {0}	Live Art isn't in this photo: {0}
    Live Art: ảnh thường sẽ kèm ~3s chuyển động	Live Art: normal photos will include ~3s of motion
    Logo HASSELBLAD · Create to Inspire trong ảnh, không mã máy.	HASSELBLAD logo · Create to Inspire on the photo, no model code.
    Làm sạch các hạt nhiễu ở vùng tối và mảng màu trơn, đồng thời giữ lại trọn vẹn chi tiết thật như sợi tóc, vân vải hay chữ viết.	Smooths out grain in dark areas and flat surfaces while keeping fine real-world textures like hair, fabric, and text intact.
    Lưu thêm bản không cắt 65:24, không áp bộ lọc.	Also saves an uncropped version without the 65:24 crop and filter.
    Lỗi camera ({0})	Camera error ({0})
    Lỗi chụp ({0})	Capture error ({0})
    Lỗi mở phiên đêm ({0})	Night session error ({0})
    Lỗi tạo phiên camera: {0}	Camera session error: {0}
    Lỗi xem trước ({0})	Preview error ({0})
    Lỗi xem trước: {0}	Preview error: {0}
    Lỗi xử lý ảnh: {0}	Photo processing error: {0}
    MediaStore không mở được luồng ghi cho {0}	MediaStore couldn't open a write stream for {0}
    Màu chân thực	True-to-life
    Máy chặn app bên thứ ba mở ống kính {0}mm (ID {1}); 	The device blocks third-party apps from opening the {0}mm lens (ID {1});
    Máy không cho app mở chế độ đêm riêng	The device doesn't let the app open its own night mode
    Máy không cho chụp độ phân giải tối đa cùng xem trước — chuyển sang HQ ghép nhiều khung.	The device can't shoot at maximum resolution together with the preview — switched to multi-frame HQ.
    Máy không chụp được ở chế độ đêm riêng	The device can't capture in its own night mode
    Máy không hỗ trợ chế độ đêm riêng	This device doesn't support its own night mode
    Máy không mở chế độ đêm riêng cho app ngoài — dùng LUNA Night của app	The device doesn't offer its night mode to third-party apps — using the app's LUNA Night
    Máy đang vững · bấm nút chụp để dừng sớm	Steady · tap the shutter to stop early
    Mỗi lần chỉ thêm tối đa {0} LUT, đã bỏ qua {1} file	You can add up to {0} LUT(s) at a time; {1} file(s) skipped
    Mức phần cứng Camera2: 	Camera2 hardware level:
    Nhấn tăng hoặc giảm âm lượng như nút chụp thật.	Press volume up or down like a real shutter button.
    Nhập file .cube	Import .cube file
    Nền mờ theo màu ảnh, logo HASSELBLAD trên, tên máy + thông số dưới.	Blurred background from the photo colours, HASSELBLAD logo above, device name + details below.
    Phiên bản màu xanh rêu của giao diện X2D II (thân, khối màn hình, phím, nút tiêu cự, tay cầm). Tắt: đen xám như mặc định. Áp dụng khi đóng Cài đặt.	Moss-green version of the X2D II interface (body, screen block, keys, focal buttons, grip). Off: default grey-black. Applies when Settings is closed.
    Phát lại hoạt ảnh chào mừng Yume. và chọn chế độ	Replay the Yume. welcome animation and mode picker
    Phát tiếng “tách” khi chụp.	Plays a “click” when shooting.
    Phơi sáng kép chỉ dùng ở chế độ ảnh thường: hãy tắt Chụp nhanh / HQ / Night ART / Live Art trước	Double exposure only works in Normal mode: turn off Fast Mode / HQ / Night ART / Live Art first
    Phơi sáng kép: chụp ảnh thứ nhất	Double exposure: take the first shot
    Phơi sáng {0}s · {1} khung	Exposure {0}s · {1} frames
    RAW 1× HDR+: chụp 4–5 khung RAW và ghép 1× bằng Catmull-Rom 4×4, triệt tiêu hoàn toàn đốm ANR.	RAW 1x HDR+: captures 4–5 RAW frames and merges at 1x with Catmull-Rom 4x4, eliminating ANR blotches.
    Rực rỡ thông minh	Adaptive vibrant
    Rực, mịn	Vivid, fine
    S/ISO thủ công: EV tạm không có tác dụng.	Manual S/ISO: EV has no effect for now.
    Slide đậm	Rich slide
    Thiếu dòng LUT_3D_SIZE	Missing LUT_3D_SIZE line
    Thiếu phiên LUNA Night	Missing LUNA Night session
    Thiếu phiên phơi sáng lâu	Missing long exposure session
    Thuật toán xử lí hình ảnh: LUNA. 4I	Image processing engine: LUNA. 4I
    Trộn phơi sáng kép không thành công — đã lưu ảnh thứ hai	Double exposure blend failed — saved the second shot
    Tên bộ lọc mới	New filter name
    Tên máy | logo HASSELBLAD in ngay trong ảnh, không nền.	Device name | HASSELBLAD logo printed on the photo, no background.
    Tích hợp sẵn 3 phong cách màu AI: Hassle Cinema (điện ảnh sâu lắng, bụi bặm), Vibrant (rực rỡ hài hòa theo bối cảnh) và Real Color (màu chân thực gần với mắt nhìn nhất).	Includes 3 AI color styles: Hassle Cinema (deep, gritty film look), Vibrant (balanced scene-aware pop), and Real Color (true-to-life accuracy).
    Tăng độ rõ ở những đường nét thật của chủ thể, hạn chế viền trắng khó chịu hay cảm giác bị chỉnh quá tay.	Enhances real edges on your subject without artificial halos or an over-processed smartphone look.
    Tắt mọi âm thanh khi điện thoại ở chế độ im lặng hoặc rung.	Mutes all sounds when the phone is in silent or vibrate mode.
    Tắt: chỉ lưu ảnh đã cắt 65:24, không khung, không chữ.	Off: saves only the 65:24 crop, no frame, no text.
    Tự nhận biết cảnh nắng gắt, trong nhà hay thiếu sáng để giảm cháy sáng ở vùng đèn/trời và giữ vùng tối sâu, rõ khối.	Adapts to bright sun, indoor lamps, or low light to prevent blown highlights while keeping shadows deep and dimensional.
    Tự động: ưu tiên Camera2 Extensions (AUTO/HDR) -> RAW 1× HDR+ -> Burst 4–5 khung tắt ANR.	Auto: prefers Camera2 Extensions (AUTO/HDR) -> RAW 1x HDR+ -> 4–5 frame ANR-off Burst.
    Viền rộng, logo XPAN góc trái.	Wide border, XPAN logo at the left corner.
    Viền trắng kèm watermark thông số máy.	White border with a device-spec watermark.
    Vệt sáng không thành công (lỗi căn chỉnh hoặc thiếu bộ nhớ) — đã lưu ảnh 1 khung	Light trails failed (alignment error or not enough memory) — saved a 1-frame photo
    Vệt sáng không thành công: chỉ nhận được 1 khung — đã lưu ảnh thường	Light trails failed: only 1 frame received — saved a normal photo
    Vệt sáng · bấm để dừng	Light trails · tap to stop
    Xem lại các thay đổi của phiên bản {0}	Review the changes in version {0}
    Xem lại hiệu ứng khởi động	Replay launch animation
    Xoá LUT	Delete LUT
    Xoá "{0}"?	Delete "{0}"?
    Xoá bộ lọc	Delete filter
    Xử lí nhanh trên mọi chế độ chụp	Fast across every shooting mode
    camera ngoài	external camera
    camera trước / không rõ hướng	front camera / unknown facing
    chờ {0}s · tone {1}s · khử nhiễu {2}s · làm nét {3}s · xử lí+lưu {4}s	wait {0}s · tone {1}s · denoise {2}s · sharpen {3}s · process+save {4}s
    có	yes
    cần Android 12+	requires Android 12+
    decodeRegion trả về null	decodeRegion returned null
    dựng khung hình video lỗi	building video frames failed
    khung RAW lệch tỉ lệ so với JPEG	RAW frame aspect ratio differs from the JPEG
    khung không cùng kích thước	frames differ in size
    không	no
    không có	none
    không có bảng luồng ảnh	no stream configuration map
    không có kích thước JPEG	no JPEG size available
    không có kích thước xem trước	no preview size available
    không có tiêu cự	no focal length
    không ghép được Motion Photo (JPEG lạ hoặc XMP quá lớn)	couldn't build the Motion Photo (unusual JPEG or XMP too large)
    không giải mã được JPEG chuẩn	couldn't decode the reference JPEG
    không hỗ trợ cỡ {0}x{1}	size {0}x{1} not supported
    không mở được ảnh để ghi	couldn't open the photo for writing
    không thu đủ khung hình cho clip	couldn't gather enough frames for the clip
    không đọc lại được ảnh để ghép	couldn't re-read the photo to merge
    máy không cho đọc thông số	cannot read characteristics
    máy không có bộ mã hoá H.264	this device has no H.264 encoder
    máy không mã hoá được video H.264	this device can't encode H.264 video
    máy không mở cho app	not available to apps
    mã hoá video lỗi ({0})	video encoding failed ({0})
    trực tiếp	directly
    vùng cắt RAW quá nhỏ	RAW crop area too small
    {0} {1}k: căn {2} ghép {3} nét {4} nén {5} = {6}s	{0} {1}f: align {2} merge {3} sharpen {4} encode {5} = {6}s
    {0} — có thể cầm máy tự do	{0} — you can move the phone freely
    {0}: không ra video	{0}: no video produced
    Âm thanh chụp: {0}	Shutter sound: {0}
    Âm thanh khoá nét như máy ảnh cơ.	Focus-lock sound like a mechanical camera.
    Đang xử lý LUT, vui lòng chờ…	Processing LUT, please wait…
    Đen trắng, hạt	B&W, grainy
    Điện ảnh sâu	Deep cinema
    Đã cập nhật bộ lọc "{0}"	Updated filter "{0}"
    Đã lưu bộ lọc "{0}". Giữ vào tên bộ lọc để đổi tên hoặc xoá.	Saved filter "{0}". Long-press the filter name to rename or delete it.
    Đã lưu ảnh chính, nhưng lỗi 	Main photo saved, but errors:
    Đã lưu ảnh có khung vào Pictures/Xpan-Mode	Framed photo saved to Pictures/Xpan-Mode
    Đã thêm {0} LUT	Added {0} LUT(s)
    Đã thêm {0} LUT, {1} file lỗi: {2}	Added {0} LUT(s), {1} file(s) failed: {2}
    Đã trộn hai lần phơi sáng	Blended the two exposures
    Đã tắt Live Art (HQ / RAW / UP không đi cùng Live Art)	Turned off Live Art (HQ / RAW / UP can't be combined with Live Art)
    Đã tắt Live Art (không đi cùng Night ART)	Turned off Live Art (can't be combined with Night ART)
    Đã tắt chế độ chất lượng cao (phơi sáng lâu dùng bộ ghép riêng)	Turned off high quality (Long exposure uses its own merger)
    Đã tắt chế độ chất lượng cao (thiếu sáng dùng bộ ghép riêng)	Turned off high quality (Low light uses its own merger)
    Đã tắt hẹn giờ	Timer turned off
    Đã tắt phơi sáng kép	Double exposure off
    Đã tắt phơi sáng lâu (HQ dùng bộ ghép riêng)	Turned off Long exposure (HQ uses its own merger)
    Đã tắt phơi sáng lâu (không đi cùng thiếu sáng)	Turned off Long exposure (can't be combined with Low light)
    Đã tắt thiếu sáng (HQ dùng bộ ghép riêng)	Turned off Low light (HQ uses its own merger)
    Đã tắt thiếu sáng (không đi cùng phơi sáng lâu)	Turned off Low light (can't be combined with Long exposure)
    Đã tắt vệt sáng (HQ không dùng cùng vệt sáng)	Turned off Light trails (HQ can't be combined with Light trails)
    Đã tắt vệt sáng (không đi cùng thiếu sáng)	Turned off Light trails (can't be combined with Low light)
    Đã xoá LUT "{0}"	Deleted LUT "{0}"
    Đèn đêm, quầng đỏ	Night, red halo
    Đóng băng khung, âm bản → xám → ảnh bay về album. Chờ xử lý xong mới chụp tấm tiếp.	Freeze frame, negative → grey → photo flies to the album. Wait for processing before the next shot.
    Đặt máy lên chân đế hoặc chỗ vững, bấm chụp rồi bấm lại để dừng	Put the phone on a tripod or a steady surface, tap to start and tap again to stop
    Đổi tên LUT	Rename LUT
    Đổi tên bộ lọc	Rename filter
    Độ nét tự nhiên, không bị gắt giả	Natural sharpness, never harsh
    đang dùng zoom của camera chính nên có thể chỉ là crop, không phải tele thật.	using the main camera's zoom instead, so this may be a crop rather than a real telephoto.
    Ảnh 1/2 · giờ chụp ảnh thứ hai	Shot 1/2 · now take the second shot
    Ảnh này đã có khung rồi	This photo already has a frame
    Ảnh động · ~3s	Motion photo · ~3s
    ảnh gốc: 	original photo:
    ẩn: trùng tiêu cự	hidden: duplicate focal length
    ẩn: độ phân giải thấp (mono/macro/depth)	hidden: low resolution (mono/macro/depth)
    Ống kính này không cho app chỉnh tay tốc độ/ISO.	This lens doesn't let the app set shutter/ISO manually.
    Ống kính này không có RAW	This lens has no RAW
    Ống kính này không lấy nét tay được	This lens can't focus manually
    Ống kính đang chọn không có RAW	The selected lens has no RAW
    Ống kính đang chọn không có đèn flash	The selected lens has no flash
    Ống kính đọc được: 	Readable lenses:
    Khác	More
    Khung · Âm thanh · Hẹn giờ · Lưới	Frame · Sound · Timer · Grid
    Chạm mũi tên để đổi hướng	Tap arrow to change direction
    Sửa lỗi treo 13% khi lưu ảnh	Fixed 13% photo save freeze
    Khắc phục triệt để tình trạng đứng tiến trình lưu ở chế độ Thường và Chụp nhanh.	Completely resolved save progress stalls in Normal and Fast modes.
    Tương thích Oppo & Samsung	Oppo & Samsung compatibility
    Tách riêng bộ đọc Camera2 cho ColorOS & OneUI, giữ nguyên độ ổn định các dòng máy khác.	Isolated Camera2 profiles for ColorOS & OneUI while keeping other devices rock-solid.
    Nhập tối đa 10 LUT mỗi lần	Import up to 10 LUTs at once
    Nâng giới hạn nhập file .cube từ 2 lên 10 LUT/lần, kiểm tra an toàn chống văng app.	Raised .cube import limit from 2 to 10 LUTs per batch with crash-safe validation.
    Tối ưu tốc độ xử lý ảnh	Faster image processing
    Tăng tốc bộ lọc màu AI và lược bỏ bước thừa cho bộ lọc thường & LUT để lưu nhanh hơn.	Accelerated AI color filters and removed redundant passes for regular filters & LUTs.
    Đồng bộ màu xem trước & ảnh lưu	1:1 preview & output color match
    Giữ chuẩn màu và tông sắc của bộ lọc thông thường cùng LUT 3D giống hệt khung ngắm.	Matches regular filters and 3D LUT colors and tones identically to the viewfinder.
    Cập nhật & Ổn định hệ thống	Updates & system stability
    Tối ưu đa luồng, bộ nhớ đệm LUT và tự động kiểm tra bản cập nhật mới từ xa.	Optimized multithreading, LUT caching, and automatic remote update checks.
    Ngày lễ	Holiday
    Noel Cổ điển	Noel Classic
    Noel Đỏ lễ hội	Noel Crimson
    Noel Thông & Vàng	Noel Pine & Gold
    Noel Tuyết phủ	Noel Snow
    Logo luna. ở giữa, thông số phía dưới.	Centered luna. logo with EXIF info below.
    Dải trắng mỏng, logo luna. trái, thông số phải.	Slim white bar, luna. logo left, EXIF right.
    Tên máy | logo luna. in ngay trong ảnh, không nền.	Device name | luna. logo overlaid on photo, no border.
    Logo luna. · Create your moment trong ảnh, không mã máy.	luna. logo · Create your moment in photo, no device name.
    Nền mờ theo màu ảnh, logo luna. trên, tên máy dưới.	Ambient blurred backdrop, luna. top, device & EXIF below.
    Khung trắng tuyết, bông tuyết đỏ, tên máy phía dưới.	Snow-white frame, red snowflakes, device name below.
    Viền đỏ thẫm lễ hội, chữ vàng ánh kim và tên máy.	Festive crimson border, metallic gold accent & device name.
    Nền xanh thông Noel, lá thông vàng, tên máy và thông số.	Christmas pine-green frame, gold sprigs, device & EXIF.
    Bông tuyết mảnh & tên máy in trong ảnh, không viền.	Delicate snowflakes & device name in photo, borderless.
    Khung ảnh Luna & Giáng sinh	Luna & Christmas Frames
    Phân nhóm khung Hasselblad, Luna (logo mới) và Ngày lễ với 4 mẫu khung Noel đặc biệt.	Organized into Hasselblad, Luna (new logo), and Holiday with 4 festive Noel frames.
    Hỗ trợ khung cho Live Photo	Frames for Live Photo
    Mọi kiểu khung mới hoạt động đồng bộ trên tất cả chế độ chụp, bao gồm Live Art / Live Photo.	All new frame styles work seamlessly across every mode, including Live Art / Live Photo.
    Sửa lỗi treo 13% & giao diện Intro	13% Save Fix & Intro Polish
    Khắc phục đứng tiến trình lưu ảnh, sửa lệch chữ Intro và nâng cao độ ổn định hệ thống.	Fixed 13% save stall, aligned Intro pill text, and improved overall stability.
    Khởi động lại X2D	Restart X2D
    AI Bố cục · Bật	AI Framing · On
    AI Offline trên máy (thêm Gemini API Key để phân tích sâu hơn)	On-device Offline AI (add Gemini API Key for deeper scene insight)
    Bố cục gọn gàng, chủ thể nổi bật	Clean composition, clear subject focus
    Bố cục đối xứng rõ nét, tập trung chủ thể	Crisp symmetry, strong subject focus
    Di chuyển điện thoại đến vị trí đề xuất	Move your phone to the suggested position
    Giữ thiết bị ổn định...	Hold device steady...
    Hybrid · Cloud Gemini Vision + AI Offline trên máy	Hybrid · Cloud Gemini Vision + On-device AI
    Hủy	Cancel
    LUNA. FRAME AI Key (Tùy chọn)	LUNA. FRAME AI Key (Optional)
    Tách nền sạch sẽ, loại bỏ chi tiết thừa	Clean background separation, minimal clutter
    Tái cấu trúc	Reframe
    Xoay dọc máy để chụp đẹp hơn	Rotate vertically for a better frame
    Xoay ngang máy để chụp rộng hơn	Rotate horizontally for a wider frame
    Giữ góc này	Keep angle
    Chân dung dáng đứng, chụp dọc nổi bật hơn	Standing portrait shines in vertical frame
    Chủ thể vươn cao, chụp dọc lấy trọn chiều sâu	Tall subject fits best in vertical frame
    Bố cục dọc gọn gàng, tôn chủ thể hơn	Vertical framing highlights the subject
    Đường chân trời rộng, chụp ngang thoáng đãng hơn	Wide horizon breathes better horizontally
    Khung ngang cân đối chủ thể và không gian	Horizontal frame balances subject and space
    Bối cảnh trải rộng, chụp ngang giàu chiều sâu hơn	Wide scene gains depth in landscape
    Chân dung cận cảnh	Close-up portrait
    Đô thị hiện đại	Modern urban
    Chân dung trong trẻo	Crisp portrait
    Chân dung điện ảnh	Cinematic portrait
    Tông ấm rực film	Warm vivid film
    Cảnh sắc đậm đà	Rich vivid scenery
    Đơn sắc tối giản	Minimal monochrome
    Tương phản kịch tính	Dramatic contrast
    Ánh sáng dịu nhẹ	Soft natural light
    Xoay trái {0}° cho thẳng	Rotate left {0}° to level
    Xoay phải {0}° cho thẳng	Rotate right {0}° to level
    Nghiêng +{0}° góc nghệ thuật	Tilt +{0}° for artistic angle
    Nghiêng -{0}° góc nghệ thuật	Tilt -{0}° for artistic angle
    Hạ thấp máy, hướng lên nhẹ	Lower camera, angle slightly up
    Nâng cao máy, góc 45°	Raise camera to 45° high angle
    Giữ máy ngang tầm mắt	Hold camera at eye level
    Góc nghiêng nghệ thuật chuẩn	Creative tilt locked
    Góc máy chuẩn	Camera angle locked
    Tập trung chủ thể, bố cục gọn gàng	Centered subject, balanced framing
    Tỷ lệ 1/3 hài hòa, chủ thể nổi bật	Rule of thirds balance, standout subject
    Xóa	Clear
    Đang chuẩn bị khung ngắm, vui lòng thử lại	Preparing viewfinder, please try again
    Đường dẫn rõ ràng, bố cục cân bằng	Clear leading lines, balanced composition
    Để trống để dùng 100% AI Offline. Nhập Gemini API Key nếu muốn bật thêm phân tích ngữ nghĩa Cloud AI.	Leave blank for 100% Offline AI. Enter a Gemini API Key to enable deeper Cloud Vision analysis.
    Hỗ trợ ID camera Oppo & Samsung	Oppo & Samsung Camera ID Support
    Nhận diện và tối ưu ID ống kính vật lý cho các dòng máy Oppo và Samsung.	Improved physical lens ID detection and optimization for Oppo and Samsung devices.
    Animation Hasselblad X2D II	Hasselblad X2D II Boot Animation
    Nút nguồn giữ khởi động X2D II với hiệu ứng ánh sáng logo H & HASSELBLAD mượt mà.	Hold the power shutter to boot X2D II with a smooth metallic H & HASSELBLAD light sequence.
    Watermark mới & hỗ trợ Live Photo	New Watermarks & Live Photo Support
    Thêm khung Luna (logo mới) và 4 mẫu Giáng sinh, hoạt động đồng bộ trên cả Live Photo.	Added Luna frames (new logo) and 4 Christmas frames, working seamlessly across Live Photo.
    Nhập 10 LUT 3D cùng lúc	Import 10 3D LUTs at Once
    Cho phép thêm tối đa 10 tệp .cube mỗi lần kèm đồng bộ màu xem trước 1:1 chuẩn xác.	Import up to 10 .cube files in one batch with exact 1:1 preview-to-output color accuracy.
    Xử lý ảnh nhanh hơn 1,5 lần	1.5x Faster Image Processing
    Tối ưu thuật toán xử lý hình ảnh và bộ lọc màu giúp tốc độ lưu ảnh nhanh hơn 1,5 lần.	Optimized image pipeline and color filters for over 1.5x faster photo processing.
    Sửa lỗi tải ảnh & ổn định hệ thống	Image Loading Fix & Stability
    Khắc phục triệt để lỗi load ảnh, treo tiến trình lưu ảnh và tăng độ mượt khi chụp liên tục.	Fixed image loading issues, saving stalls, and improved smoothness during burst shooting.
    Tinh chỉnh giao diện (UI) mới	Refreshed UI Design
    Làm mới giao diện, bộ ảnh Intro mùa đông và màn Tham gia nhóm mở trực tiếp liên kết Zalo.	Polished interface, refreshed winter Intro gallery, and redesigned Join Group with direct Zalo link.
    + Thêm vào màn hình	+ Add to Home
    Giữ màn hình chính để thêm	Long-press Home to add
    Mở nhanh XPAN, X2D II, FAST, HQ	Quick launch XPAN, X2D II, FAST, HQ
    Mở nhanh chế độ chụp, xem ảnh XPAN 65:24 và xoay chọn màu ngay ngoài màn hình chính.	Quick-launch camera modes, view your latest XPAN 65:24 shot, and dial film colors right from home.
    Thêm Widget ở màn hình chính	Add Home Screen Widgets
    Trắng	White
    Xoay vòng chọn màu & chụp nhanh	Dial film color & launch shutter
    Đen	Dark
    Ảnh XPAN 65:24 gần nhất & EXIF	Latest XPAN 65:24 photo & EXIF
    Tham gia nhóm	Join Group
    Cộng đồng chính thức	Official Community
    Nhóm Zalo Hassle Kam.	Hassle Kam. Zalo Group
    Nhận bản cập nhật mới nhất, chia sẻ ảnh và trao đổi trực tiếp.	Get the latest updates, share photos, and chat directly with the community.
    Quét mã QR	Scan QR code
    Không tìm thấy ứng dụng để mở liên kết	No app found to open link
    Khởi động Hasselblad X2D II	Hasselblad X2D II Boot Sequence
    Thêm nút nguồn giữ để khởi động X2D II kèm hiệu ứng ánh sáng logo H & HASSELBLAD mượt mà.	Hold the power shutter to boot X2D II with a smooth metallic H & HASSELBLAD light sequence.
    Thước cân bằng X2D thích ứng	Adaptive X2D Spirit Level
    Thanh đo cân bằng và hướng máy tự động đảo vai trò linh hoạt theo tư thế cầm ngang hay dọc.	Horizon and pitch level bars automatically swap roles seamlessly for landscape or portrait shooting.
    Giao diện Intro & Tham gia nhóm mới	Refreshed Intro & Join Group Screen
    Làm mới bộ ảnh mùa đông trong Intro và thiết kế lại màn Tham gia nhóm với nút mở nhanh Zalo.	Refreshed winter photo showcase in Intro and redesigned Join Group with a direct Zalo link button.
    Đồng bộ màu & nhập 10 LUT 3D	1:1 Color Match & 10-LUT Import
    Giữ chuẩn màu xem trước 1:1, tăng tốc bộ lọc AI và cho phép nhập tối đa 10 tệp .cube mỗi lần.	Exact 1:1 preview-to-output color match, faster AI filters, and batch import up to 10 .cube LUTs.
    Không đủ bộ nhớ để đọc file LUT này	Not enough memory to read this LUT file
    Máy phản hồi chậm khi chụp — vui lòng bấm chụp lại	Camera responded slowly — please tap shutter again
    không hỗ trợ chụp thường	does not support standard capture
    Đặt lại nút nguồn & màn hình khởi động X2D II để kiểm tra lại.	Reset the X2D II power button & boot animation to preview again.
    Bầu trời & Ngoại cảnh	Sky & Outdoors
    Chân dung ấm	Warm Portrait
    Chủ thể đặt điểm 1/3, hậu cảnh thoáng sạch	Subject on rule-of-thirds with clean background
    Kéo gần chủ thể bằng tele, loại bỏ chi tiết thừa	Telephoto framing removes distractions
    Màu sắc rực rỡ	Vivid Colors
    Nắng vàng	Golden Hour
    Sáng lạnh / Tuyết	Cool Bright / Snow
    Thiên nhiên	Nature & Foliage
    Thiếu sáng điện ảnh	Cinematic Low-Light
    Tiền cảnh tạo chiều sâu, chủ thể nổi bật	Foreground depth makes the subject stand out
    Tách chủ thể khỏi hậu cảnh, bố cục cân đối	Subject separated from background, balanced frame
    Tách chủ thể khỏi hậu cảnh, bố cục gọn gàng	Subject separated from background, clean frame
    Ánh sáng tự nhiên	Natural Light
    Đã áp dụng bộ lọc	Filter applied
    Đêm & Ánh đèn	Night & Lights
    Đường phố tương phản	High-Contrast Street
    Kiến trúc & Đường phố	Architecture & Street
    """#
}
