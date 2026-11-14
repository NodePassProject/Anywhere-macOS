//
//  TextWithColorfulIcon.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import SwiftUI

struct TextWithColorfulIcon<F, B>: View where F : ShapeStyle, B : ShapeStyle {
    let title: String.LocalizationValue
    let comment: StaticString?
    let systemName: String
    let foregroundStyle: F
    let backgroundStyle: B

    init(title: String.LocalizationValue, comment: StaticString? = nil, systemName: String, foregroundStyle: F, backgroundStyle: B) {
        self.title = title
        self.comment = comment
        self.systemName = systemName
        self.foregroundStyle = foregroundStyle
        self.backgroundStyle = backgroundStyle
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(foregroundStyle)
                .frame(width: 26, height: 26)
                .background(backgroundStyle, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            Text(String(localized: title, comment: comment))
        }
    }
}

struct TextWithColorfulIconAndCustomImage<F, B>: View where F : ShapeStyle, B : ShapeStyle {
    let title: String.LocalizationValue
    let comment: StaticString?
    let imageName: String
    let foregroundStyle: F
    let backgroundStyle: B

    init(title: String.LocalizationValue, comment: StaticString? = nil, imageName: String, foregroundStyle: F, backgroundStyle: B) {
        self.title = title
        self.comment = comment
        self.imageName = imageName
        self.foregroundStyle = foregroundStyle
        self.backgroundStyle = backgroundStyle
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(imageName)
                .interpolation(.high)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)
                .foregroundStyle(foregroundStyle)
                .frame(width: 26, height: 26)
                .background(backgroundStyle, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            Text(String(localized: title, comment: comment))
        }
    }
}
