# Đêm Rừng Sâu – Roblox

Game sinh tồn trong rừng: ban ngày chặt cây, đập đá, hái quả và giữ lửa trại; ban đêm xác sống kéo ra từ rìa rừng. Sống sót **30 đêm** để chiến thắng. Chơi được 1 người hoặc nhiều người.

## Cách chơi
- **Lửa trại là sự sống.** Quái không dám bước vào vùng sáng của lửa: lỡ bước vào là bị đốt, và chúng không nhìn thấy người đứng trong vùng sáng. Nhưng lửa **ăn củi liên tục** (đêm ăn nhanh hơn ngày). Củi càng ít thì vùng sáng càng co lại; hết củi là hết vùng an toàn.
- **Ban ngày (2:30):** cầm rìu ra rừng, click để **chặt cây** (lấy 🪵 gỗ) và **đập đá** (lấy 🪨 đá). Tới bụi quả bấm **E** để **hái quả** 🫐. Cây, đá và bụi quả sẽ mọc lại sau một lúc.
- **Thêm củi:** đứng cạnh lửa trại, giữ **E** để bỏ hết gỗ đang có vào lửa.
- **Đói:** thanh no giảm dần theo thời gian. Bấm **F** để ăn quả. Đói lả là mất máu.
- **Bàn chế tạo** (cạnh lửa trại, bấm **C**):
  - Rìu đá: chặt gấp đôi, đánh đau hơn
  - Băng gạc: hồi đầy máu
  - Súng lục, Shotgun, Súng trường (bấm **R** để nạp đạn)
  - Nâng cấp lửa trại (tối đa cấp 4): vùng sáng to hơn, chứa nhiều củi hơn
- **Ban đêm (2:00):** xác sống tràn vào. Chúng biết tìm đường vòng qua cây, và có loại **xác sống chạy** rất nhanh. Cứ **5 đêm** lại có **KẺ RÌNH RẬP**, một con trùm khổng lồ.
- **Bình minh:** mọi quái vật cháy rụi, người đã gục được hồi sinh ở trại.
- Cả đội gục hết là thua, và khu rừng làm lại từ đầu.

## Mở trong Roblox Studio
- **Nhanh nhất:** tạo file place bằng `python3 tools/build_place.py src ForestSurvival.rbxlx`, rồi trong Studio chọn **File → Open from File** → **Play**.
- **Dùng Rojo** (sửa code trên máy là Studio tự cập nhật):
  1. Cài toolchain bằng [Rokit](https://github.com/rojo-rbx/rokit): `rokit install`
  2. Chạy `rojo serve`
  3. Trong Studio, mở một Baseplate, cài plugin Rojo rồi bấm **Connect** → **Play**.
- Muốn thử nhiều người: tab **Test** → **Clients and Servers**.

## Cấu trúc
- `src/shared` → ReplicatedStorage/Shared: `Config` (mọi con số cân bằng game), `Types`, `Util/`
- `src/server` → ServerScriptService/Server: `init.server.luau` nạp mọi module trong `Systems/` (gọi `init()` rồi `start()`)
  - `Systems/PlayerData.luau`: tài nguyên, độ no, đồ đã có, leaderstats
  - `Systems/World.luau`: sinh rừng (cây, đá, bụi quả), lửa trại, bàn chế tạo
  - `Systems/Zombies.luau`: quái đêm, trùm, AI tìm đường, sợ lửa
  - `Systems/Combat.luau`: rìu, súng, đạn, ăn uống, chế tạo
  - `Systems/DayNight.luau`: vòng ngày/đêm, ánh sáng, sinh quái, thắng/thua
- `src/client` → StarterPlayerScripts/Client: `init.client.luau` nạp mọi module trong `Controllers/`
  - `Controllers/HudController.luau`: điều khiển, HUD, bảng chế tạo

Server quyết định mọi thứ (sát thương, tài nguyên, chế tạo); client chỉ gửi "tôi vung rìu / bắn về hướng này", nên người chơi khó hack.

## Tuỳ chỉnh
Mở `src/shared/Config.luau`:
- `NIGHTS_TO_WIN`: số đêm cần sống sót (để `99` nếu muốn thử thách dài)
- `DAY_LENGTH`, `NIGHT_LENGTH`: độ dài ngày/đêm
- `FIRE_*`: tốc độ cháy củi, bán kính vùng sáng
- `TREE_COUNT`, `ROCK_COUNT`, `BUSH_COUNT`: độ dày của rừng
- `Recipes`: công thức và giá chế tạo

## Kiểm tra code
- Định dạng: `stylua src` (CI chạy `stylua --check src`)
- Lint: `selene src`

## Ý tưởng nâng cấp tiếp
- Lưu kỷ lục bằng DataStore
- Âm thanh, đuốc cầm tay, bẫy
- Nhiệm vụ đi tìm người lạc trong rừng
