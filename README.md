# Sinh Tồn Zombie – Roblox

Game bắn zombie theo đợt (wave survival), chơi được cả 1 người lẫn nhiều người.

## Cách chơi
- Zombie kéo tới theo từng đợt, đợt sau đông hơn, trâu hơn, nhanh hơn. Từ đợt 3 có thêm **zombie chạy**.
- **Cứ 5 đợt có 1 BOSS** to gấp đôi, máu rất trâu, đánh rất đau; hạ được thưởng 1000 điểm. Boss sau trâu hơn boss trước.
- Zombie **biết tìm đường** vòng qua tường và chướng ngại vật (PathfindingService), nên bạn dựng map thoải mái.
- **Giữ chuột trái** để bắn, **R** để nạp đạn (hết đạn thì tự nạp), **phím số 1/2/3** để đổi súng. Bắn trúng đầu thì sát thương x2.
- 3 loại súng: **Súng lục** (có sẵn), **Shotgun** (1200 điểm, 7 viên mỗi phát), **Súng trường** (2500 điểm, bắn liên thanh).
- Bấm **B** (hoặc nút 🛒) để mở cửa hàng: nâng sát thương, nâng tốc độ bắn, hồi máu, mua súng.
- Ai gục giữa đợt thì phải chờ tới lúc nghỉ mới được hồi sinh. Cả đội gục hết là **GAME OVER**, chơi lại từ đợt 1 với súng lục.

## Phát triển (Rojo)
1. Cài toolchain bằng [Rokit](https://github.com/rojo-rbx/rokit): `rokit install` (đọc phiên bản từ `rokit.toml`)
2. Đồng bộ code: `rojo serve`
3. Trong Roblox Studio, cài plugin Rojo rồi bấm **Connect**.
4. Bấm **Play**. Muốn thử nhiều người: tab Test → Clients and Servers.

**Không muốn cài Rojo?** Chạy `python3 tools/build_place.py src ZombieSurvival.rbxlx` để tạo file place, rồi mở bằng Studio (File → Open from File).

## Cấu trúc
- `src/shared` → ReplicatedStorage/Shared: `Config` (cân bằng game), `Types`, `Util/`
- `src/server` → ServerScriptService/Server: `init.server.luau` nạp mọi module trong `Systems/` (gọi `init()` rồi `start()`)
  - `Systems/PlayerData.luau`: dữ liệu người chơi, leaderstats
  - `Systems/Zombies.luau`: sinh zombie/boss, AI, tìm đường
  - `Systems/Combat.luau`: súng, đạn, nạp đạn, xử lý bắn, cửa hàng
  - `Systems/Rounds.luau`: vòng đợt, boss mỗi 5 đợt, hồi sinh, game over
- `src/client` → StarterPlayerScripts/Client: `init.client.luau` nạp mọi module trong `Controllers/`
  - `Controllers/HudController.luau`: bắn, đạn, HUD, thanh máu boss, hit marker, cửa hàng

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
- Lưu kỷ lục bằng DataStore
- Âm thanh, hiệu ứng máu, animation đánh của zombie
- Thêm loại zombie (nổ, phun axit), lựu đạn
