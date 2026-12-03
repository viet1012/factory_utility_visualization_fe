# legacy_ui — UI cũ (nhánh `main`)

Snapshot giao diện nhánh `main` để dùng song song với UI mới, đổi bằng nút
**Switch to classic UI / Switch to new UI** trên sidebar
(`UiStyleController`, `UiStyleSwitcher` trong `utility_dashboard/shared/theme/`).

- Chỉ chứa file khác nhau giữa `main` và nhánh UI mới, cộng các file `main`
  import (trực tiếp / gián tiếp) tới chúng. File còn lại dùng chung với UI mới.
- Import trong thư mục này đều là `package:` URI: trỏ vào `legacy_ui/...` nếu
  file đó có bản snapshot, ngược lại trỏ vào file dùng chung.
- UI cũ chỉ có chế độ tối (bộ lọc sáng tắt khi ở classic).

Sửa tay duy nhất so với `main`: `utility_dashboard/utility_dashboard_screen.dart`
thêm `footerAction: UiStyleToggleButton(...)` cho `IndustrialSideTabBar`.

Tạo lại: `python tool/snapshot_legacy_ui.py .` (xoá thư mục này trước, rồi
thêm lại sửa tay ở trên).
