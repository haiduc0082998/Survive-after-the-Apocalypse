# Thành Phố Chết – Roblox

Game sinh tồn zombie trong một thành phố bỏ hoang. Bạn khởi đầu **chỉ với một cây xà beng**. Ban ngày vào các toà nhà lục rương, tủ đồ để tìm đồ ăn, nước uống, vũ khí, kể cả súng, và đập bàn ghế, thùng, xe hỏng để lấy vật liệu nâng cấp căn cứ. Ban đêm zombie tràn vào từ rìa thành phố. Sống sót **30 đêm** để chiến thắng. Chơi được 1 người hoặc nhiều người.

## Cách chơi
- **Vào nhà lục đồ:** mọi toà nhà đều có cửa đi vào. Tới rương, tủ đồ, tủ lạnh... giữ **E** để cạy mở. Đồ bên trong là ngẫu nhiên, có khi trống trơn.

  | Toà nhà | Hay có |
  |---|---|
  | Nhà dân | tủ lạnh, tủ đồ, rương: đồ ăn, nước, đôi khi có gậy, súng lục |
  | Siêu thị | kệ hàng đầy đồ ăn, nước |
  | Đồn cảnh sát | tủ súng: đạn, súng lục, shotgun, súng trường (hiếm) |
  | Phòng khám | tủ thuốc: băng gạc |
  | Gara | hộp đồ nghề: sắt vụn, xăng, rìu cứu hoả (hiếm) |

- **Đập đồ lấy vật liệu:** cầm vũ khí cận chiến click vào bàn, ghế, thùng gỗ để lấy 🪵 gỗ; thùng sắt, xe hỏng để lấy ⚙ sắt vụn, có khi có cả ⛽ xăng.
- **Vũ khí:** xà beng (có sẵn) → gậy bóng chày → rìu cứu hoả. Súng lục, shotgun, súng trường dùng chung kho đạn dự trữ, bấm **R** để nạp. Nhặt trùng súng đã có thì được đổi thành đạn.
- **Sinh tồn:** thanh no và thanh nước giảm dần. **F** để ăn, **G** để uống, **H** để băng bó. Đói hoặc khát quá là mất máu.
- **Căn cứ** ở giữa thành phố:
  - **Máy phát điện + đèn pha:** zombie sợ ánh sáng, không thấy người đứng trong vùng sáng, bước vào là bị đốt. Máy phát **ăn xăng liên tục**, hết xăng là đèn tắt. Giữ **E** ở máy phát để đổ xăng.
  - **Bàn chế tạo** (bấm **C**):
    - Nâng cấp **Đèn pha** (tối đa cấp 4): vùng sáng to hơn, chứa nhiều xăng hơn
    - Xây **Rào chắn** (gỗ rồi sắt): zombie phải đi qua cổng
    - Lắp **Súng máy tự động** (3 cấp)
    - Chế băng gạc, đạn tự chế
- **Ban ngày (3 phút):** vài zombie lang thang trên phố, chỉ đuổi khi bạn tới gần.
- **Ban đêm (2 phút):** cả bầy kéo tới, biết tìm đường qua phố và cửa nhà. Cứ 5 đêm lại có **GÃ KHỔNG LỒ**, một con trùm.
- **Bình minh:** zombie cháy rụi, người gục được hồi sinh, một nửa số rương đã mở được làm mới, đồ đạc bị đập mọc lại.
- Cả đội gục hết là thua, và thành phố làm lại từ đầu.

## Mở trong Roblox Studio
- **Nhanh nhất:** tạo file place bằng `python3 tools/build_place.py src CitySurvival.rbxlx`, rồi trong Studio chọn **File → Open from File** → **Play**.
- **Dùng Rojo:** `rokit install` → `rojo serve` → trong Studio mở một Baseplate, cài plugin Rojo, bấm **Connect** → **Play**.
- Muốn thử nhiều người: tab **Test** → **Clients and Servers**.

## Cấu trúc
- `src/shared` → ReplicatedStorage/Shared: `Config` (mọi con số, bảng loot, công thức), `Types`
- `src/server/Systems`:
  - `Net.luau`: tạo các RemoteEvent/RemoteFunction
  - `PlayerData.luau`: túi đồ, độ no/nước, vũ khí đã có, leaderstats
  - `City.luau`: sinh thành phố, toà nhà, rương/tủ (loot), đồ đập được, xe hỏng
  - `Base.luau`: máy phát, đèn pha, rào chắn, súng máy, bàn chế tạo
  - `Zombies.luau`: zombie, trùm, AI tìm đường, sợ ánh sáng, lang thang ban ngày
  - `Combat.luau`: vũ khí cận chiến, súng, đạn, dùng đồ, chế tạo/nâng cấp
  - `DayNight.luau`: vòng ngày/đêm, ánh sáng, sinh zombie, thắng/thua
- `src/client/Controllers/HudController.luau`: điều khiển, HUD, bảng nâng cấp

Server quyết định mọi thứ (loot, sát thương, vật liệu, nâng cấp); client chỉ gửi "tôi vung xà beng / bắn về hướng này", nên người chơi khó hack.

## Tuỳ chỉnh
Mở `src/shared/Config.luau`:
- `NIGHTS_TO_WIN`, `DAY_LENGTH`, `NIGHT_LENGTH`
- `CITY_RADIUS`: kích thước thành phố (3 = lưới 7×7 ô phố)
- `BuildingTypes`: các loại nhà, độ phổ biến, đồ bên trong
- `Containers`: **bảng loot** của từng loại rương/tủ (xác suất và số lượng)
- `Breakables`: đồ đập được và vật liệu rơi ra
- `Recipes`: giá nâng cấp căn cứ

## Kiểm tra code
- Định dạng: `stylua src` · Lint: `selene src`

## Ý tưởng nâng cấp tiếp
- Nhà nhiều tầng có cầu thang, cửa có thể khoá/chặn
- Lưu tiến trình bằng DataStore
- Âm thanh, đèn pin cầm tay
