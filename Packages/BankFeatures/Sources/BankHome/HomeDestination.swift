import BankDesignSystem

/// As telas de outros módulos que o Início abre. Quem as cria é o app.
public enum HomeDestination {
    /// `onFinish` recebe o aviso que o Início mostra quando ela fecha.
    case newTransaction(onFinish: (BankNotice) -> Void)
    case bills, year, settings
}
