//
//  CreateRequestView.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//

import SwiftUI
import Combine
import MapKit

struct CreateRequestView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var requestManager = DisasterRequestManager.shared
    @StateObject private var deviceManager = DeviceManager.shared

    // Form fields
    @State private var title = ""
    @State private var description = ""
    @State private var selectedPriority: RequestPriority = .normal
    @State private var selectedContactMethod: ContactMethod = .any
    @State private var selectedSkills: Set<VolunteerSkill.SkillCategory> = []
    @State private var maxVolunteers = 3
    @State private var estimatedHours = 2.0
    @State private var notes = ""

    // Location
    @State private var selectedLocation: RequestLocation?
    @State private var showingLocationPicker = false
    @State private var address = ""
    @State private var city = "台北市"
    @State private var district = ""
    @State private var landmark = ""

    // UI State
    @State private var isSubmitting = false
    @State private var showingSuccessAlert = false
    @State private var showingErrorAlert = false
    @State private var errorMessage = ""
    @State private var showingDiscardAlert = false

    var body: some View {
        NavigationStack {
            Form {
                // Basic Information Section
                Section("基本資訊") {
                    TextField("救災要求標題", text: $title)
                        .textFieldStyle(.plain)

                    TextField("詳細描述", text: $description, axis: .vertical)
                        .lineLimit(3...6)
                        .textFieldStyle(.plain)
                }

                // Priority Section
                Section("優先級") {
                    Picker("緊急程度", selection: $selectedPriority) {
                        ForEach(RequestPriority.allCases, id: \.self) { priority in
                            HStack {
                                Image(systemName: priority.icon)
                                    .foregroundColor(Color(priority.color))
                                Text(priority.rawValue)
                            }
                            .tag(priority)
                        }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                }

                // Location Section
                Section("地點資訊") {
                    Button {
                        showingLocationPicker = true
                    } label: {
                        HStack {
                            Image(systemName: "location.circle.fill")
                                .foregroundColor(.blue)

                            VStack(alignment: .leading) {
                                if let location = selectedLocation {
                                    Text(location.displayAddress)
                                        .foregroundColor(.primary)
                                } else {
                                    Text("選擇地點")
                                        .foregroundColor(.secondary)
                                }
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    TextField("城市", text: $city)
                    TextField("區域", text: $district)
                    TextField("詳細地址", text: $address)
                    TextField("地標 (選填)", text: $landmark)
                }

                // Required Skills Section
                Section("所需技能") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 2), spacing: 8) {
                        ForEach(VolunteerSkill.SkillCategory.allCases, id: \.self) { skill in
                            SkillSelectionButton(
                                skill: skill,
                                isSelected: selectedSkills.contains(skill)
                            ) {
                                toggleSkill(skill)
                            }
                        }
                    }
                }

                // Additional Settings Section
                Section("其他設定") {
                    HStack {
                        Text("需要志工人數")
                        Spacer()
                        Stepper("\(maxVolunteers) 人", value: $maxVolunteers, in: 1...10)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("預計所需時間")
                            Spacer()
                            Text("\(Int(estimatedHours)) 小時")
                                .foregroundColor(.secondary)
                        }

                        Slider(value: $estimatedHours, in: 0.5...24, step: 0.5)
                    }

                    Picker("聯絡方式", selection: $selectedContactMethod) {
                        ForEach(ContactMethod.allCases, id: \.self) { method in
                            HStack {
                                Image(systemName: method.icon)
                                Text(method.rawValue)
                            }
                            .tag(method)
                        }
                    }
                    .pickerStyle(MenuPickerStyle())
                }

                // Notes Section
                Section("備註") {
                    TextField("其他說明或特殊需求", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                        .textFieldStyle(.plain)
                }

                // Submit Section
                Section {
                    Button {
                        submitRequest()
                    } label: {
                        HStack {
                            if isSubmitting {
                                ProgressView()
                                    .scaleEffect(0.8)
                            } else {
                                Image(systemName: "paperplane.fill")
                            }
                            Text(isSubmitting ? "提交中..." : "發出救災要求")
                        }
                        .frame(maxWidth: .infinity)
                        .foregroundColor(.white)
                        .padding()
                        .background(isFormValid && !isSubmitting ? Color.red : Color.gray)
                        .cornerRadius(8)
                    }
                    .disabled(!isFormValid || isSubmitting)
                }
            }
            .navigationTitle("發出救災要求")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") {
                        if hasChanges {
                            showingDiscardAlert = true
                        } else {
                            dismiss()
                        }
                    }
                }
            }
            .sheet(isPresented: $showingLocationPicker) {
                LocationPickerView(selectedLocation: $selectedLocation)
            }
            .alert("放棄編輯", isPresented: $showingDiscardAlert) {
                Button("放棄", role: .destructive) {
                    dismiss()
                }
                Button("取消", role: .cancel) { }
            } message: {
                Text("您確定要放棄目前的輸入內容嗎？")
            }
            .alert("提交成功", isPresented: $showingSuccessAlert) {
                Button("確定") {
                    dismiss()
                }
            } message: {
                Text("您的救災要求已成功提交，我們會盡快為您媒合適合的志工。")
            }
            .alert("提交失敗", isPresented: $showingErrorAlert) {
                Button("確定") { }
                Button("重試") {
                    submitRequest()
                }
            } message: {
                Text(errorMessage)
            }
        }
    }

    // MARK: - Computed Properties

    private var isFormValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        selectedLocation != nil &&
        !selectedSkills.isEmpty &&
        !city.isEmpty &&
        !address.isEmpty
    }

    private var hasChanges: Bool {
        !title.isEmpty || !description.isEmpty || selectedLocation != nil ||
        !selectedSkills.isEmpty || !notes.isEmpty
    }

    // MARK: - Methods

    private func toggleSkill(_ skill: VolunteerSkill.SkillCategory) {
        if selectedSkills.contains(skill) {
            selectedSkills.remove(skill)
        } else {
            selectedSkills.insert(skill)
        }
    }

    private func submitRequest() {
        guard isFormValid else { return }
        guard let deviceId = deviceManager.deviceId else {
            errorMessage = "設備尚未註冊，請稍後再試"
            showingErrorAlert = true
            return
        }

        isSubmitting = true

        // Create location object
        let location = RequestLocation(
            coordinate: selectedLocation?.coordinate ?? LocationCoordinate(latitude: 25.0330, longitude: 121.5654),
            address: address,
            city: city,
            district: district.isEmpty ? nil : district,
            landmark: landmark.isEmpty ? nil : landmark
        )

        // Create request object
        let request = DisasterRequest(
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            description: description.trimmingCharacters(in: .whitespacesAndNewlines),
            priority: selectedPriority,
            location: location,
            requiredSkills: Array(selectedSkills).map { $0.rawValue },
            contactMethod: selectedContactMethod,
            creatorDeviceId: deviceId,
            maxVolunteers: maxVolunteers,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        // Set estimated duration
        var updatedRequest = request
        updatedRequest.estimatedDuration = estimatedHours * 3600 // Convert to seconds

        debugPrint("🆘 提交救災要求: \(request.title)")

        requestManager.createRequest(updatedRequest)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [self] completion in
                    isSubmitting = false

                    switch completion {
                    case .finished:
                        showingSuccessAlert = true
                        debugPrint("✅ 救災要求提交成功")
                    case .failure(let error):
                        errorMessage = error.localizedDescription
                        showingErrorAlert = true
                        debugPrint("❌ 救災要求提交失敗: \(error.localizedDescription)")
                    }
                },
                receiveValue: { createdRequest in
                    debugPrint("📋 已創建救災要求: \(createdRequest.title)")
                }
            )
            .store(in: &requestManager.cancellables)
    }
}

// MARK: - Skill Selection Button
struct SkillSelectionButton: View {
    let skill: VolunteerSkill.SkillCategory
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: skill.icon)
                    .font(.system(size: 16))
                    .foregroundColor(isSelected ? .white : .blue)

                Text(skill.rawValue)
                    .font(.caption2)
                    .multilineTextAlignment(.center)
                    .foregroundColor(isSelected ? .white : .primary)
            }
            .frame(height: 50)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.blue : Color(.systemGray6))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.blue, lineWidth: isSelected ? 0 : 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - Location Picker View
struct LocationPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedLocation: RequestLocation?

    @State private var cameraPosition = MapCameraPosition.region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 25.0330, longitude: 121.5654),
            span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
        )
    )
    @State private var pinLocation = CLLocationCoordinate2D(latitude: 25.0330, longitude: 121.5654)
    @Namespace private var mapScope

    var body: some View {
        NavigationStack {
            VStack {
                MapReader { reader in
                    Map(position: $cameraPosition, scope: mapScope) {
                        Marker("選擇位置", coordinate: pinLocation)
                            .tint(.red)
                    }
                    .onTapGesture { location in
                        if let coordinate = reader.convert(location, from: .local) {
                            pinLocation = coordinate
                            updateSelectedLocation(coordinate: coordinate)
                        }
                    }
                    .mapScope(mapScope)
                }
                .onChange(of: cameraPosition) { _, _ in
                    // Update pin location when camera moves
                }

                VStack(spacing: 12) {
                    HStack {
                        Image(systemName: "location.fill")
                            .foregroundColor(.red)
                        Text("拖動地圖或點擊選擇位置")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    if let location = selectedLocation {
                        Text("已選擇: \(location.coordinate.latitude, specifier: "%.4f"), \(location.coordinate.longitude, specifier: "%.4f")")
                            .font(.caption)
                            .foregroundColor(.blue)
                    }
                }
                .padding()
            }
            .navigationTitle("選擇地點")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("確定") {
                        dismiss()
                    }
                    .disabled(selectedLocation == nil)
                }
            }
        }
        .onAppear {
            updateSelectedLocation(coordinate: pinLocation)
        }
    }

    private func updateSelectedLocation(coordinate: CLLocationCoordinate2D) {
        selectedLocation = RequestLocation(
            coordinate: LocationCoordinate(from: coordinate),
            address: "",
            city: "台北市",
            district: nil,
            landmark: nil
        )
    }
}

struct MapPin: Identifiable {
    let id = UUID()
    let coordinate: CLLocationCoordinate2D
}

#Preview {
    CreateRequestView()
}
