# Sinh Tồn Zombie – Roblox

Game bắn zombie theo đợt (wave survival), chơi được cả 1 người lẫn nhiều người.

## Cách chơi
- Zombie kéo tới theo từng đợt, mỗi đợt đông hơn, trâu hơn, nhanh hơn. Từ đợt 3 sẽ có thêm **zombie chạy** (nhanh nhưng yếu máu hơn).
- **Giữ chuột trái** để bắn. Bắn trúng đầu thì sát thương x2.
- Bắn trúng được +10 điểm, hạ gục được +50, sống sót qua đợt được thêm 100 × số đợt.
- Bấm **B** (hoặc nút 🛒) để mở cửa hàng: nâng sát thương, nâng tốc độ bắn, hồi đầy máu.
- Ai gục giữa đợt thì phải chờ tới lúc nghỉ giữa đợt mới được hồi sinh. Nếu cả đội gục hết là **GAME OVER** và chơi lại từ đợt 1.

## Phát triển (Rojo)
1. Cài toolchain bằng [Rokit](https://github.com/rojo-rbx/rokit): `rokit install` (đọc phiên bản từ `rokit.toml`)
2. Đồng bộ code: `rojo serve`
3. Trong Roblox Studio, cài plugin Rojo rồi bấm **Connect**.
4. Bấm **Play**. Muốn thử nhiều người: tab Test → Clients and Servers.

**Không muốn cài Rojo?** Chạy `python3 tools/build_place.py src ZombieSurvival.rbxlx` để tạo file place, rồi mở bằng Studio (File → Open from File).

## Cấu trúc
- `src/shared` → ReplicatedStorage/Shared: `Config` (cân bằng game), `Types`, `Util/`
- `src/server` → ServerScriptService/Server: `init.server.luau` nạp mọi module trong `Systems/` (gọi `init()` rồi `start()`)
  - `Systems/ZombieGame.luau`: vòng đợt, sinh zombie, AI, xử lý bắn, cửa hàng
- `src/client` → StarterPlayerScripts/Client: `init.client.luau` nạp mọi module trong `Controllers/`
  - `Controllers/HudController.luau`: bắn, HUD, giao diện cửa hàng

Thêm hệ thống mới = thêm 1 ModuleScript vào `Systems/` hoặc `Controllers/` có hàm `init()`/`start()`, không cần sửa entry point.

## Kiểm tra code
- Định dạng: `stylua src` (CI chạy `stylua --check src`)
- Lint: `selene src` (lần đầu có thể cần `selene generate-roblox-std`)
- GitHub Actions (`.github/workflows/ci.yml`) tự chạy 2 lệnh trên mỗi lần push/PR.

## Tuỳ chỉnh
- **Cân bằng game**: mọi con số nằm trong `src/shared/Config.luau`.
- **Điểm sinh zombie**: tạo Folder `ZombieSpawns` trong Workspace rồi bỏ vài Part vào. Không có thì game tự tạo 4 điểm cách tâm map 90 stud.
- **Thư viện ngoài**: bỏ comment dòng tương ứng trong `wally.toml`, chạy `wally install`, rồi thêm `"Packages": { "$path": "Packages" }` vào ReplicatedStorage trong `default.project.json`.

## Ý tưởng nâng cấp tiếp
- Zombie tìm đường bằng PathfindingService
- Nhiều loại súng (shotgun, súng trường), có đạn và nạp đạn
- Zombie boss mỗi 5 đợt
- Lưu kỷ lục bằng DataStore
- Âm thanh, hiệu ứng máu, hit marker
