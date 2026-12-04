//
//  HorizontalCarouselView.swift
//  MedKit
//
//  Created by Rishik Dev on 29/06/26.
//

import SwiftUI

extension EnvironmentValues {
    /// Width of the enclosing carousel, so cells can size themselves relative to it instead of the screen.
    @Entry var carouselWidth: CGFloat? = nil
}

struct HorizontalCarouselView<Content: View>: View {
    @ViewBuilder let content: Content
    @State private var width: CGFloat?
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack {
                content
            }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { newWidth in
            width = newWidth
        }
        .environment(\.carouselWidth, width)
    }
}

#Preview {
    HorizontalCarouselView {
        ForEach(0..<5) { item in
            Text(item, format: .number)
        }
    }
}
