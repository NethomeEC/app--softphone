// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'LibreVoice';

  @override
  String get tabKeypad => 'Telefone';

  @override
  String get tabRecents => 'Recentes';

  @override
  String get settings => 'Configurações';

  @override
  String get cancel => 'Cancelar';

  @override
  String get delete => 'Apagar';

  @override
  String get close => 'Fechar';

  @override
  String get retry => 'Tentar novamente';

  @override
  String get configure => 'Configurar';

  @override
  String get show => 'Mostrar';

  @override
  String get hide => 'Ocultar';

  @override
  String get noAccount => 'Nenhuma conta configurada';

  @override
  String get engineStartFailed => 'Não foi possível iniciar o motor SIP';

  @override
  String get regRegistered => 'Registrado';

  @override
  String get regRegistering => 'Registrando…';

  @override
  String get regFailed => 'Não registrado';

  @override
  String get regDisconnected => 'Desconectado';

  @override
  String regErrorAuth(int code) {
    return 'Usuário ou senha incorretos ($code)';
  }

  @override
  String get regErrorNotFound => 'Usuário não encontrado (404)';

  @override
  String get regErrorTimeout => 'O servidor não responde (408)';

  @override
  String get regErrorConnection => 'Não foi possível conectar ao servidor';

  @override
  String regErrorOther(int code, String reason) {
    return '$code $reason';
  }

  @override
  String tlsRejected(String detail) {
    return 'Certificado do servidor inválido: $detail';
  }

  @override
  String get tlsRejectedHint =>
      'Se o seu servidor usa um certificado próprio ou autoassinado, importe a CA dele em Configurações › Certificados confiáveis.';

  @override
  String get dialHint => 'Número ou ramal';

  @override
  String get dialDelete => 'Apagar dígito';

  @override
  String get dialCall => 'Ligar';

  @override
  String get errorCallInProgress => 'Já há uma chamada em andamento';

  @override
  String get errorMicPermission =>
      'É preciso permitir o microfone para fazer chamadas';

  @override
  String errorCallFailed(String detail) {
    return 'Não foi possível ligar: $detail';
  }

  @override
  String get callEnded => 'Chamada encerrada';

  @override
  String get callNotCompleted => 'Não foi possível completar a chamada';

  @override
  String callEndedReason(String reason) {
    return 'Chamada encerrada ($reason)';
  }

  @override
  String get callOnHold => 'Em espera';

  @override
  String get callRemoteHold => 'Em espera (remoto)';

  @override
  String get callCalling => 'Chamando…';

  @override
  String get callIncoming => 'Chamada recebida';

  @override
  String get callRinging => 'Tocando…';

  @override
  String get callConnecting => 'Conectando…';

  @override
  String get callInProgress => 'Em andamento';

  @override
  String get audioEncrypted => 'Áudio criptografado (SRTP)';

  @override
  String get audioNotEncrypted => 'Áudio sem criptografia';

  @override
  String get actionMute => 'Mudo';

  @override
  String get actionHold => 'Espera';

  @override
  String get actionKeypad => 'Teclado';

  @override
  String get actionSpeaker => 'Alto-falante';

  @override
  String get actionAudio => 'Áudio';

  @override
  String get actionAnswer => 'Atender';

  @override
  String get actionReject => 'Recusar';

  @override
  String get actionHangup => 'Desligar';

  @override
  String get audioRouteTitle => 'Saída de áudio';

  @override
  String get routeEarpiece => 'Telefone';

  @override
  String get routeSpeaker => 'Alto-falante';

  @override
  String get routeBluetooth => 'Bluetooth';

  @override
  String get routeHeadset => 'Fone com fio';

  @override
  String get recentsEmpty => 'Ainda não há chamadas';

  @override
  String get recentsLocalOnly =>
      'O histórico fica salvo apenas neste dispositivo.';

  @override
  String get clearHistory => 'Apagar histórico';

  @override
  String get clearHistoryTitle => 'Apagar todo o histórico?';

  @override
  String get clearHistoryBody =>
      'Todas as chamadas serão removidas deste dispositivo.';

  @override
  String get historyMissed => 'Perdida';

  @override
  String get historyRejected => 'Recusada';

  @override
  String get historyIncoming => 'Recebida';

  @override
  String get historyOutgoing => 'Efetuada';

  @override
  String get historyCancelled => 'Cancelada';

  @override
  String get historyNotAnswered => 'Não atendida';

  @override
  String get historyEncrypted => 'Criptografada';

  @override
  String get yesterday => 'Ontem';

  @override
  String get accountTitle => 'Conta SIP';

  @override
  String get serverLabel => 'Domínio ou servidor SIP';

  @override
  String get serverHint => 'pbx.exemplo.com';

  @override
  String get serverTlsHelper =>
      'Com TLS, deve coincidir com o certificado do servidor';

  @override
  String get invalidServer => 'Servidor inválido';

  @override
  String get userLabel => 'Usuário / ramal';

  @override
  String get invalidUser => 'Usuário inválido';

  @override
  String get passwordLabel => 'Senha';

  @override
  String get passwordKeep => 'Deixe em branco para manter a atual';

  @override
  String get required => 'Obrigatório';

  @override
  String get displayNameLabel => 'Nome de exibição (opcional)';

  @override
  String get transportLabel => 'Transporte';

  @override
  String get portLabel => 'Porta (opcional)';

  @override
  String get portHelper =>
      'Em branco: a do transporte ou a indicada pelo DNS (SRV)';

  @override
  String get invalidPort => 'Porta inválida';

  @override
  String get srtpLabel => 'Criptografia do áudio (SRTP)';

  @override
  String get srtpMandatory => 'Obrigatória';

  @override
  String get srtpOptional => 'Opcional (se o servidor suportar)';

  @override
  String get srtpDisabled => 'Desativada';

  @override
  String insecureTransportTitle(String transport) {
    return '$transport não criptografa a sinalização';
  }

  @override
  String get insecureTransportBody =>
      'Usuário, números discados e chaves do áudio trafegam sem criptografia. Use TLS se o seu servidor permitir.';

  @override
  String get advancedOptions => 'Opções avançadas';

  @override
  String get authUserLabel => 'Usuário de autenticação';

  @override
  String get authUserHelper => 'Somente se for diferente do usuário / ramal';

  @override
  String get proxyLabel => 'Proxy de saída';

  @override
  String get proxyHint => 'proxy.exemplo.com:5060';

  @override
  String get stunLabel => 'Servidor STUN';

  @override
  String get stunHint => 'stun.exemplo.com:3478';

  @override
  String get stunHelper => 'Ajuda com o áudio atrás de NAT';

  @override
  String get hostPortFormat => 'Formato: host ou host:porta';

  @override
  String get saveAndConnect => 'Salvar e conectar';

  @override
  String get logout => 'Sair (apaga a senha)';

  @override
  String get settingsAccount => 'Conta SIP';

  @override
  String get settingsAccountNone => 'Não configurada';

  @override
  String get settingsCertificates => 'Certificados confiáveis';

  @override
  String settingsCertificatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count certificados próprios',
      one: '1 certificado próprio',
      zero: 'Apenas autoridades públicas',
    );
    return '$_temp0';
  }

  @override
  String get settingsAudioDevices => 'Dispositivos de áudio';

  @override
  String get settingsBackground => 'Receber chamadas em segundo plano';

  @override
  String get settingsBackgroundSubtitle =>
      'Mantém a conta conectada com uma notificação permanente.';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get languageSystem => 'O do sistema';

  @override
  String get settingsLogs => 'Registros de diagnóstico';

  @override
  String get settingsAbout => 'Sobre o LibreVoice';

  @override
  String get aboutBody =>
      'Softphone SIP livre, sem anúncios e sem rastreamento. Licença MPL-2.0.';

  @override
  String get certTitle => 'Certificados confiáveis';

  @override
  String get certExplain =>
      'Se o seu servidor usa um certificado próprio ou autoassinado, importe a CA dele (arquivo .pem, .crt ou .cer). A verificação TLS continua ativa: apenas esse certificado é adicionado aos confiáveis.';

  @override
  String get certImport => 'Importar certificado';

  @override
  String get certEmpty => 'Você não importou nenhum certificado.';

  @override
  String get certInvalid => 'O arquivo não contém certificados válidos.';

  @override
  String certAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count certificados adicionados',
      one: '1 certificado adicionado',
    );
    return '$_temp0';
  }

  @override
  String get certAlreadyTrusted => 'Esse certificado já tinha sido importado.';

  @override
  String get certRemoveTitle => 'Remover este certificado?';

  @override
  String get certRemoveBody =>
      'As conexões TLS com servidores que dependem dele deixarão de funcionar.';

  @override
  String get certRemove => 'Remover';

  @override
  String certExpires(String date) {
    return 'Expira em $date';
  }

  @override
  String certExpired(String date) {
    return 'Expirou em $date';
  }

  @override
  String get certFingerprint => 'Impressão digital SHA-256';

  @override
  String get audioInput => 'Microfone';

  @override
  String get audioOutput => 'Alto-falante / fones';

  @override
  String get audioSystemDefault => 'Padrão do sistema';

  @override
  String get logsTitle => 'Registros SIP';

  @override
  String get logsCopyAll => 'Copiar tudo';

  @override
  String get logsCopied => 'Registros copiados';

  @override
  String get actionTransfer => 'Transferir';

  @override
  String get transferTitle => 'Transferir chamada';

  @override
  String get transferHint => 'Ramal ou número';

  @override
  String callTransferring(String number) {
    return 'Transferindo para $number…';
  }

  @override
  String callTransferred(String number) {
    return 'Transferida para $number';
  }

  @override
  String transferFailed(String reason) {
    return 'Não foi possível transferir ($reason)';
  }

  @override
  String get tabContacts => 'Contatos';

  @override
  String get contactsSearch => 'Buscar contatos';

  @override
  String get contactsEmpty => 'Ainda não há contatos';

  @override
  String get contactsNoResults => 'Nenhum resultado';

  @override
  String get contactsFavorites => 'Favoritos';

  @override
  String get contactsAll => 'Todos';

  @override
  String get contactAdd => 'Novo contato';

  @override
  String get contactEdit => 'Editar contato';

  @override
  String get contactName => 'Nome';

  @override
  String get contactNumber => 'Número ou ramal';

  @override
  String get contactAddNumber => 'Adicionar número';

  @override
  String get contactNameRequired => 'Digite um nome';

  @override
  String get contactNumberRequired => 'Adicione pelo menos um número';

  @override
  String get contactDeleteTitle => 'Excluir contato?';

  @override
  String contactDeleteBody(String name) {
    return '$name será excluído do LibreVoice.';
  }

  @override
  String get contactFavoriteAdd => 'Adicionar aos favoritos';

  @override
  String get contactFavoriteRemove => 'Remover dos favoritos';

  @override
  String get contactAddToContacts => 'Adicionar aos contatos';

  @override
  String get contactFromDevice => 'Do dispositivo';

  @override
  String get contactsDeviceTitle => 'Contatos do dispositivo';

  @override
  String get contactsDeviceBody =>
      'Mostra os contatos do sistema. São lidos apenas neste dispositivo e nunca são enviados a lugar nenhum.';

  @override
  String get contactsDeviceAllow => 'Permitir';

  @override
  String get contactsDeviceDenied =>
      'Sem permissão para ler os contatos. Ative-a nas configurações do sistema.';

  @override
  String contactPickNumber(String name) {
    return 'Ligar para $name';
  }

  @override
  String get save => 'Salvar';

  @override
  String get edit => 'Editar';

  @override
  String get actionHideKeypad => 'Ocultar teclado';

  @override
  String get settingsSectionAccount => 'Conta';

  @override
  String get settingsSectionCalls => 'Chamadas';

  @override
  String get settingsSectionGeneral => 'Geral';

  @override
  String get accountName => 'Nome da conta';

  @override
  String get accountNameHint => 'Escritório';

  @override
  String get accountsTitle => 'Contas SIP';

  @override
  String accountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count contas',
      one: '1 conta',
      zero: 'Nenhuma',
    );
    return '$_temp0';
  }

  @override
  String get accountAdd => 'Adicionar conta';

  @override
  String get accountEdit => 'Editar conta';

  @override
  String get accountDelete => 'Excluir conta';

  @override
  String get accountDeleteBody =>
      'Os dados e a senha serão apagados deste dispositivo.';

  @override
  String get presenceOnline => 'Conectada';

  @override
  String get presenceAway => 'Ausente';

  @override
  String get presenceOffline => 'Desconectada';

  @override
  String callVia(String name) {
    return 'Por $name';
  }

  @override
  String errorAccountOffline(String name) {
    return 'A conta $name não está conectada.';
  }

  @override
  String get accountsManage => 'Gerenciar contas';

  @override
  String get dialPasteNoNumber =>
      'A área de transferência não contém um número.';
}
