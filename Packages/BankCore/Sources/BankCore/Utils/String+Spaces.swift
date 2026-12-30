extension String {
    /// Sem espaços nas pontas nem repetidos no meio.
    public var withoutExtraSpaces: String {
        split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
