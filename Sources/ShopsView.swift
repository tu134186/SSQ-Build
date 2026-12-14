import SwiftUI
import MapKit
import CoreLocation

final class ShopFinder: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var items: [MKMapItem] = []
    @Published var loading = false
    @Published var denied = false
    @Published var userLocation: CLLocation?

    private let manager = CLLocationManager()

    func start() {
        loading = true
        denied = false
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        let status = manager.authorizationStatus
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if status == .denied || status == .restricted {
            denied = true
            loading = false
        } else {
            manager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.requestLocation()
        } else if status == .denied || status == .restricted {
            denied = true
            loading = false
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.first else { return }
        userLocation = loc

        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = "福利彩票"
        req.region = MKCoordinateRegion(center: loc.coordinate,
                                        latitudinalMeters: 8000,
                                        longitudinalMeters: 8000)
        MKLocalSearch(request: req).start { resp, _ in
            DispatchQueue.main.async {
                let list = resp?.mapItems ?? []
                self.items = list.sorted {
                    let d0 = $0.placemark.location?.distance(from: loc) ?? .greatestFiniteMagnitude
                    let d1 = $1.placemark.location?.distance(from: loc) ?? .greatestFiniteMagnitude
                    return d0 < d1
                }
                self.loading = false
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.loading = false
        }
    }

    func distanceText(_ item: MKMapItem) -> String {
        guard let loc = userLocation, let p = item.placemark.location else { return "" }
        let m = loc.distance(from: p)
        if m < 1000 { return "\(Int(m)) 米" }
        return String(format: "%.1f 公里", m / 1000)
    }
}

struct ShopsView: View {
    @Environment(\.presentationMode) private var presentationMode
    @StateObject private var finder = ShopFinder()

    var body: some View {
        ZStack {
            T.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("附近彩票店")
                            .font(F(18, .bold))
                            .foregroundColor(T.ink)
                        Text("搜的是手机地图里的「福利彩票」，以地图为准")
                            .font(F(10.5))
                            .foregroundColor(T.sub)
                    }
                    Spacer()
                    Button {
                        presentationMode.wrappedValue.dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 24))
                            .foregroundColor(T.faint)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 10)

                content
            }
        }
        .onAppear { finder.start() }
    }

    @ViewBuilder
    private var content: some View {
        if finder.loading {
            VStack(spacing: 10) {
                ProgressView()
                Text("正在定位、搜索附近门店…")
                    .font(F(12.5))
                    .foregroundColor(T.sub)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if finder.denied {
            emptyBox(
                icon: "location.slash",
                title: "没有定位权限",
                desc: "去「设置 → 隐私 → 定位服务」里允许双色球使用位置，再回来试一次。"
            )
        } else if finder.items.isEmpty {
            emptyBox(
                icon: "mappin.slash",
                title: "附近没搜到彩票店",
                desc: "可能是这一带地图里没收录，换个地方再试，或者直接用地图 App 搜「福利彩票」。"
            )
        } else {
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 8) {
                    ForEach(Array(finder.items.enumerated()), id: \.offset) { pair in
                        shopRow(pair.element)
                    }
                    Text("距离按直线算的，实际走路看导航")
                        .font(F(10.5))
                        .foregroundColor(T.faint)
                        .padding(.top, 6)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 26)
            }
        }
    }

    private func shopRow(_ item: MKMapItem) -> some View {
        Button {
            item.openInMaps(launchOptions: [
                MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking
            ])
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(T.softRed).frame(width: 38, height: 38)
                    Image(systemName: "mappin")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(T.red)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name ?? "福利彩票")
                        .font(F(13.5, .semibold))
                        .foregroundColor(T.ink)
                        .lineLimit(1)
                    Text(item.placemark.title ?? "")
                        .font(F(11))
                        .foregroundColor(T.sub)
                        .lineLimit(2)
                    HStack(spacing: 8) {
                        Text(finder.distanceText(item))
                            .font(F(11, .semibold))
                            .foregroundColor(T.red)
                        if let phone = item.phoneNumber, !phone.isEmpty {
                            Text(phone)
                                .font(F(10.5))
                                .foregroundColor(T.blue)
                        }
                    }
                }

                Spacer(minLength: 4)
                Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                    .font(.system(size: 14))
                    .foregroundColor(T.faint)
            }
            .padding(12)
            .cardStyle(radius: 14)
        }
        .buttonStyle(PressableStyle())
    }

    private func emptyBox(icon: String, title: String, desc: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .light))
                .foregroundColor(T.faint)
            Text(title)
                .font(F(14.5, .semibold))
                .foregroundColor(T.ink)
            Text(desc)
                .font(F(12))
                .foregroundColor(T.sub)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.horizontal, 30)
            Button {
                finder.start()
            } label: {
                Text("重新搜索")
                    .font(F(13.5, .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(T.red))
            }
            .buttonStyle(PressableStyle())
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
