import SwiftUI
import UIKit

struct SettingsView: View {
    @AppStorage("serverURL") private var serverURL = ""
    @AppStorage("apiKey") private var apiKey = ""
    @State private var info = ""
    @State private var authorized: Bool?
    @State private var source = SourceInfo()
    @State private var phone = ""
    @State private var code = ""
    @State private var password = ""
    @State private var codeSent = false

    var body: some View {
        NavigationStack {
            Form {
                Section("السيرفر") {
                    TextField("https://source.example.com", text: $serverURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    SecureField("API Key", text: $apiKey)
                    Button("اختبار الاتصال") { run { try await connect() } }
                }

                if authorized != nil {
                    Section("معلومات السورس") {
                        TextField("اسم السورس", text: $source.name)
                        TextField("المعرّف (identifier)", text: $source.identifier)
                            .textInputAutocapitalization(.never)
                        TextField("وصف قصير", text: $source.subtitle)
                        TextField("وصف", text: $source.description, axis: .vertical)
                        TextField("رابط الأيقونة", text: $source.iconURL)
                            .textInputAutocapitalization(.never)
                        Button("حفظ") {
                            run { try await API.saveSource(source); info = "تم الحفظ ✅" }
                        }
                    }

                    Section("رابط السورس") {
                        if let url = URL(string: API.base + "/source.json") {
                            Text(url.absoluteString).font(.footnote).textSelection(.enabled)
                            Button("نسخ الرابط") { UIPasteboard.general.string = url.absoluteString }
                            ShareLink("مشاركة الرابط", item: url)
                        }
                    }

                    Section("تليجرام") {
                        Label(authorized == true ? "مسجّل الدخول" : "غير مسجّل",
                              systemImage: authorized == true ? "checkmark.circle.fill" : "xmark.circle")
                        if authorized != true {
                            TextField("+9665xxxxxxxx", text: $phone).keyboardType(.phonePad)
                            Button("إرسال الكود") {
                                run { try await API.sendCode(phone: phone); codeSent = true; info = "تم إرسال الكود إلى تليجرام" }
                            }
                            if codeSent {
                                TextField("الكود", text: $code).keyboardType(.numberPad)
                                SecureField("كلمة مرور التحقق بخطوتين (إن وجدت)", text: $password)
                                Button("تأكيد") {
                                    run {
                                        try await API.verify(code: code, password: password)
                                        authorized = try await API.tgStatus()
                                        info = "تم تسجيل الدخول ✅"
                                    }
                                }
                            }
                        }
                    }
                }

                if !info.isEmpty { Section { Text(info).font(.footnote) } }
            }
            .navigationTitle("الإعدادات")
            .task { if !serverURL.isEmpty { run { try await connect() } } }
        }
    }

    func connect() async throws {
        authorized = try await API.tgStatus()
        source = try await API.source()
        info = "تم الاتصال ✅"
    }

    func run(_ block: @escaping () async throws -> Void) {
        Task {
            do { try await block() }
            catch { info = error.localizedDescription }
        }
    }
}
