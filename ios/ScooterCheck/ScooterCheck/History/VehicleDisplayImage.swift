import SwiftUI
import UIKit

// MARK: - User preference

enum VehicleDisplayImagePreferences {
    private static func key(for vehicleId: String) -> String {
        "vehicle.preferModelImage.\(vehicleId)"
    }

    static func prefersModelImage(vehicleId: String) -> Bool {
        UserDefaults.standard.bool(forKey: key(for: vehicleId))
    }

    static func setPrefersModelImage(_ value: Bool, vehicleId: String) {
        UserDefaults.standard.set(value, forKey: key(for: vehicleId))
    }
}

// MARK: - Resolution

struct VehicleDisplayImageResolution: Equatable {
    let source: VehicleImageSource
    let coverEntry: ProtocolHistoryStore.Entry?
    let photoId: UUID?
    let assetName: String
}

@MainActor
enum VehicleDisplayImage {
    static func resolve(
        vehicle: DocumentedVehicle,
        entries: [ProtocolHistoryStore.Entry],
        history: ProtocolHistoryStore = .shared
    ) -> VehicleDisplayImageResolution {
        let preferModel = VehicleDisplayImagePreferences.prefersModelImage(vehicleId: vehicle.id)
        let ordered = vehicle.entryIds.compactMap { id in entries.first { $0.id == id } }
        let coverEntry = ordered.first { $0.id == vehicle.preferredCoverEntryId }
            ?? ordered.last

        let asset = ScooterThumbnailAsset.name(for: vehicle.profile)

        if !preferModel, let entry = coverEntry ?? ordered.last {
            if let cover = entry.coverPhotoId, entry.photoIds.contains(cover),
               history.coverThumbnail(for: entry) != nil {
                return VehicleDisplayImageResolution(
                    source: .userPhoto,
                    coverEntry: entry,
                    photoId: cover,
                    assetName: asset
                )
            }
            if let lastPhoto = entry.photoIds.last,
               history.thumbnailImage(for: entry, photoId: lastPhoto) != nil {
                return VehicleDisplayImageResolution(
                    source: .userPhoto,
                    coverEntry: entry,
                    photoId: lastPhoto,
                    assetName: asset
                )
            }
        }

        if UIImage(named: asset) != nil {
            return VehicleDisplayImageResolution(
                source: .modelReference,
                coverEntry: coverEntry,
                photoId: nil,
                assetName: asset
            )
        }
        return VehicleDisplayImageResolution(
            source: .genericFallback,
            coverEntry: coverEntry,
            photoId: nil,
            assetName: ScooterThumbnailAsset.generic
        )
    }
}

// MARK: - Views

struct VehicleHeroThumbnail: View {
    let vehicle: DocumentedVehicle
    let entries: [ProtocolHistoryStore.Entry]
    var preset: ScooterModelThumbnail.SizePreset = .akten
    @ObservedObject private var history = ProtocolHistoryStore.shared

    private var resolution: VehicleDisplayImageResolution {
        VehicleDisplayImage.resolve(vehicle: vehicle, entries: liveEntries)
    }

    private var liveEntries: [ProtocolHistoryStore.Entry] {
        vehicle.entryIds.compactMap { id in
            history.entries.first { $0.id == id }
        }
    }

    var body: some View {
        VehicleDisplayImageView(resolution: resolution, preset: preset)
    }
}

struct VehicleDisplayImageView: View {
    let resolution: VehicleDisplayImageResolution
    var preset: ScooterModelThumbnail.SizePreset = .akten
    @ObservedObject private var history = ProtocolHistoryStore.shared

    var body: some View {
        Group {
            switch resolution.source {
            case .userPhoto:
                if let entry = resolution.coverEntry,
                   let photoId = resolution.photoId,
                   let image = history.thumbnailImage(for: entry, photoId: photoId)
                    ?? history.coverThumbnail(for: entry) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    modelOrGeneric
                }
            case .modelReference, .genericFallback:
                modelOrGeneric
            }
        }
        .frame(width: preset.width, height: preset.height)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.border, lineWidth: Theme.Control.hairline)
        )
        .accessibilityLabel(resolution.source.germanCaption)
    }

    @ViewBuilder
    private var modelOrGeneric: some View {
        ScooterModelThumbnail(assetName: resolution.assetName, preset: .custom(width: preset.width, height: preset.height))
    }
}

struct VehicleDisplayHeroImage: View {
    let vehicle: DocumentedVehicle
    let entries: [ProtocolHistoryStore.Entry]
    @ObservedObject private var history = ProtocolHistoryStore.shared

    private var liveEntries: [ProtocolHistoryStore.Entry] {
        vehicle.entryIds.compactMap { id in history.entries.first { $0.id == id } }
    }

    private var resolution: VehicleDisplayImageResolution {
        VehicleDisplayImage.resolve(vehicle: vehicle, entries: liveEntries)
    }

    var body: some View {
        VStack(spacing: Theme.Space.sm) {
            Group {
                switch resolution.source {
                case .userPhoto:
                    if let entry = resolution.coverEntry,
                       let photoId = resolution.photoId,
                       let image = history.thumbnailImage(for: entry, photoId: photoId) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                    } else {
                        ScooterModelThumbnail(assetName: resolution.assetName, preset: .hero)
                    }
                case .modelReference, .genericFallback:
                    ScooterModelThumbnail(assetName: resolution.assetName, preset: .hero)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: Theme.ScooterThumb.heroHeight)
            Text(resolution.source.germanCaption)
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)
                .multilineTextAlignment(.center)
        }
    }
}