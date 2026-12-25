# PingPongGoGo!

Ứng dụng iOS & iPadOS (iOS 16+) mã nguồn mở giúp **tối ưu DNS mã hóa (DoH/DoT)**, **đo Ping / Jitter / Packet Loss**, **kiểm tra Bufferbloat** và **chẩn đoán kết nối mạng toàn diện** — hoàn toàn **miễn phí ($0)**, không cần máy chủ VPN riêng và không "boost ảo".

## Tính năng chính

- **Smart DNS Benchmark & Optimizer (DoH / DoT):** Gửi truy vấn DNS chuẩn RFC 8484 thực tế từ mạng hiện tại (Wi-Fi / 4G / 5G) để xếp hạng các máy chủ DNS uy tín (Cloudflare, Google, AdGuard, Quad9, Control D, OpenDNS, Custom DoH/DoT) và tạo hồ sơ `.mobileconfig` cài đặt cục bộ ngay trên máy.
- **Game Stability & Bufferbloat:** Đo Ping, Jitter và Packet Loss theo thời gian thực tới các cụm máy chủ khu vực (Việt Nam, Singapore, Hồng Kông, Nhật Bản, Hàn Quốc, Úc, Mỹ) kèm biểu đồ Swift Charts và bài test Bufferbloat (hạng A+ đến F).
- **Speed Test & Trợ lý chẩn đoán:** Đo tốc độ tải xuống/tải lên, kiểm tra IPv4/IPv6/Edge, chấm điểm Sức khỏe mạng (0–100) và đưa ra khuyến nghị khắc phục thực tế kèm lịch sử so sánh.
- **Giao diện thích ứng iPhone & iPad:** `TabView` trên iPhone và `NavigationSplitView` trên iPad.

## Cấu trúc dự án

```text
PingPongGoGo/
├── project.yml                      # Cấu hình XcodeGen (tự sinh PingPongGoGo.xcodeproj)
├── .github/workflows/ios-ci.yml     # CI tự động chạy test + build file .ipa trên macOS
├── Packages/PingPongGoGoCore/       # Swift Package lõi (Models, Analytics, Advisor, MobileConfig)
└── App/                             # Ứng dụng SwiftUI & các dịch vụ nền tảng iOS
```

## Cách tải & cài đặt lên iPhone/iPad (không cần máy Mac)

1. Mở tab **Actions** trên GitHub repository này -> chọn lần chạy `iOS CI & IPA Build` thành công mới nhất.
2. Tải artifact **`PingPongGoGo-unsigned-ipa`** (chứa file `PingPongGoGo-unsigned.ipa`).
3. Trên máy tính Windows/Linux, dùng **Sideloadly** hoặc **AltServer / SideStore** với Apple ID miễn phí của bạn để ký và cài file `.ipa` lên iPhone/iPad.
4. Trên iPhone/iPad, vào *Cài đặt > Cài đặt chung > Quản lý VPN & Thiết bị* để tin cậy chứng chỉ nhà phát triển cá nhân của bạn và mở **PingPongGoGo!**.
