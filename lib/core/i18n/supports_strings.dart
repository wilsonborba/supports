/// Supported portal UI languages mandated by `AS3.I18N.THEME.ALL11.01`.
enum SupportsLanguage {
  en('en', 'English'),
  pt('pt', 'Portugues'),
  th('th', 'ไทย');

  const SupportsLanguage(this.code, this.nativeName);

  final String code;
  final String nativeName;

  /// Normalizes any persisted or external locale tag to `en`, `pt`, or `th`.
  static SupportsLanguage fromCode(String? rawCode) {
    if (rawCode == null) {
      return SupportsLanguage.en;
    }
    final String normalized = rawCode.trim().toLowerCase();
    if (normalized == 'pt' || normalized.startsWith('pt-') || normalized.startsWith('pt_')) {
      return SupportsLanguage.pt;
    }
    if (normalized == 'th' || normalized.startsWith('th-') || normalized.startsWith('th_')) {
      return SupportsLanguage.th;
    }
    return SupportsLanguage.en;
  }
}

/// Pure-Dart localized copy for `supports.asodya.com` across English (`en`),
/// Portuguese (`pt`), and Thai (`th`).
class SupportsStrings {
  const SupportsStrings._(this.language);

  factory SupportsStrings.of(SupportsLanguage language) =>
      SupportsStrings._(language);

  factory SupportsStrings.ofCode(String? code) =>
      SupportsStrings._(SupportsLanguage.fromCode(code));

  final SupportsLanguage language;

  String _pick(String en, String pt, String th) {
    switch (language) {
      case SupportsLanguage.en:
        return en;
      case SupportsLanguage.pt:
        return pt;
      case SupportsLanguage.th:
        return th;
    }
  }

  // Auth gate (`AsodyaPortalAuthGate`)
  String get authGateHeadline => _pick(
    'Support, built into Asodya',
    'Suporte integrado ao Asodya',
    'ศูนย์ช่วยเหลือสำหรับบริการ Asodya',
  );

  String get authGateDescription => _pick(
    'Sign in with your Asodya account to create tickets, attach files, and track staff replies in one place.',
    'Entre com sua conta Asodya para abrir chamados, enviar anexos e acompanhar respostas da equipe.',
    'ลงชื่อเข้าใช้ด้วยบัญชี Asodya เพื่อส่งคำขอ แนบไฟล์ และติดตามการตอบกลับจากทีมงาน',
  );

  String get authGateSignIn => _pick('Sign In', 'Entrar', 'เข้าสู่ระบบ');

  String get authGateChecking => _pick(
    'Checking session...',
    'Verificando sessao...',
    'กำลังตรวจสอบเซสชัน...',
  );

  String get authGateSecondary =>
      _pick('Back to asodya.com', 'Voltar para asodya.com', 'กลับสู่ asodya.com');

  String get authGateErrorFallback => _pick(
    'Unable to verify your Asodya session.',
    'Nao foi possivel verificar sua sessao Asodya.',
    'ไม่สามารถตรวจสอบเซสชัน Asodya ได้',
  );

  String prefilledAppNotice(String appName) => _pick(
    'Prefilled app: $appName',
    'Aplicativo selecionado: $appName',
    'แอปที่เลือกไว้ล่วงหน้า: $appName',
  );

  String get authGateVisualLabel => _pick(
    'Supports assistant illustration',
    'Ilustracao do assistente de suporte',
    'ภาพประกอบผู้ช่วยฝ่ายสนับสนุน',
  );

  // Shell & Navigation
  String get sectionTickets => _pick('Tickets', 'Chamados', 'คำขอช่วยเหลือ');
  String get sectionInsights => _pick('Insights', 'Indicadores', 'ข้อมูลเชิงลึก');
  String get sectionWorkspace =>
      _pick('Workspace', 'Espaco de trabalho', 'พื้นที่ทำงาน');

  String get navAllTickets =>
      _pick('All Tickets', 'Todos os Chamados', 'คำขอทั้งหมด');
  String get navOpen => _pick('Open', 'Abertos', 'เปิดอยู่');
  String get navResolved => _pick('Resolved', 'Resolvidos', 'แก้ไขแล้ว');
  String get navReportsMetrics =>
      _pick('Reports Metrics', 'Metricas de Relatorios', 'สถิติรายงาน');
  String get navNewTicket => _pick('New Ticket', 'Novo Chamado', 'สร้างคำขอใหม่');

  String get statusCardTitle => _pick('Support SLA', 'SLA de Suporte', 'สถานะบริการ SLA');

  String activeTicketsSubtitle(int count) => _pick(
    '$count active ticket(s)',
    '$count chamado(s) ativo(s)',
    '$count คำขอที่กำลังดำเนินการ',
  );

  String get allUpToDateSubtitle => _pick(
    'All tickets up to date',
    'Todos os chamados em dia',
    'คำขอทั้งหมดอัปเดตล่าสุดแล้ว',
  );

  String get topBarSearchHint => _pick(
    'Search tickets by subject, ID, or app...',
    'Buscar chamados por assunto, ID ou app...',
    'ค้นหาคำขอด้วยหัวข้อ รหัส หรือแอป...',
  );

  // Common actions
  String get retry => _pick('Retry', 'Tentar novamente', 'ลองใหม่');
  String get refresh => _pick('Refresh', 'Atualizar', 'รีเฟรช');
  String get dismissMessage =>
      _pick('Dismiss message', 'Dispensar mensagem', 'ปิดข้อความ');

  // Overview
  String get overviewTitle =>
      _pick('Support Overview', 'Visao Geral do Suporte', 'ภาพรวมการช่วยเหลือ');
  String get overviewSubtitle => _pick(
    'Track your personal ticket metrics, response times, and active threads.',
    'Acompanhe seus indicadores de atendimento, prazos de resposta e conversas ativas.',
    'ติดตามสถิติคำขอ เวลาตอบกลับ และรายการสนทนาที่กำลังดำเนินอยู่',
  );

  String totalCountLabel(int count) => _pick(
    '$count total',
    '$count no total',
    'ทั้งหมด $count รายการ',
  );

  String get openInReports =>
      _pick('Open in Reports', 'Abrir no Reports', 'เปิดใน Reports');

  String get kpiOpen => _pick('Open', 'Abertos', 'เปิดอยู่');
  String get kpiOpenHint =>
      _pick('Active requests', 'Solicitacoes ativas', 'คำขอที่เปิดอยู่');
  String get kpiWaiting => _pick('Waiting', 'Aguardando', 'รอดำเนินการ');
  String get kpiWaitingHint => _pick(
    'Pending follow-up',
    'Aguardando retorno',
    'รอการติดตามผล',
  );
  String get kpiResolved => _pick('Resolved', 'Resolvidos', 'แก้ไขแล้ว');
  String get kpiResolvedHint => _pick(
    'Completed issues',
    'Chamados concluidos',
    'ปัญหาที่แก้ไขเสร็จแล้ว',
  );
  String get kpiAvgResponse =>
      _pick('Avg Response', 'Tempo Medio', 'เวลาตอบกลับเฉลี่ย');
  String get kpiAvgResponseHint =>
      _pick('First staff reply', 'Primeira resposta', 'การตอบกลับแรกจากทีมงาน');

  String get analyticsTitle => _pick(
    'Personal Support Analytics',
    'Analise Pessoal de Suporte',
    'การวิเคราะห์ข้อมูลคำขอส่วนตัว',
  );
  String get analyticsSubtitle => _pick(
    'Interactive private charts powered by Reports.',
    'Graficos interativos privados gerados pelo Reports.',
    'กราฟแบบโต้ตอบส่วนตัวขับเคลื่อนโดย Reports',
  );
  String get exploreDetailedReport => _pick(
    'Explore Detailed Report',
    'Ver Relatorio Completo',
    'ดูรายงานโดยละเอียด',
  );
  String get personalSupportSummary => _pick(
    'Personal Support Summary',
    'Resumo Pessoal de Suporte',
    'สรุปข้อมูลคำขอส่วนตัว',
  );
  String get livePrivateRollup => _pick(
    'Live private rollup for your account.',
    'Consolidado privado em tempo real da sua conta.',
    'ข้อมูลสรุปส่วนตัวแบบเรียลไทม์สำหรับบัญชีของคุณ',
  );
  String get ticketsByStatus =>
      _pick('Tickets by Status', 'Chamados por Status', 'คำขอตามสถานะ');
  String get ticketsByStatusSubtitle => _pick(
    'Distribution across open, pending, resolved, and closed.',
    'Distribuicao entre abertos, pendentes, resolvidos e fechados.',
    'สัดส่วนคำขอสถานะเปิดอยู่ รอดำเนินการ แก้ไขแล้ว และปิดแล้ว',
  );
  String get ticketsByApplication => _pick(
    'Tickets by Application',
    'Chamados por Aplicativo',
    'คำขอตามแอปพลิเคชัน',
  );
  String get ticketsByApplicationSubtitle => _pick(
    'Ticket volume by originating Asodya app.',
    'Volume de chamados por aplicativo Asodya de origem.',
    'จำนวนคำขอจำแนกตามแอป Asodya ต้นทาง',
  );

  String get recentTicketsTitle =>
      _pick('Recent Tickets', 'Chamados Recentes', 'คำขอล่าสุด');
  String get viewAllTickets =>
      _pick('View All Tickets', 'Ver Todos os Chamados', 'ดูคำขอทั้งหมด');
  String get noTicketsTitle =>
      _pick('No support tickets yet', 'Nenhum chamado ainda', 'ยังไม่มีคำขอช่วยเหลือ');
  String get noTicketsBody => _pick(
    'Create a support ticket whenever you need help with any Asodya app.',
    'Abra um chamado sempre que precisar de ajuda com qualquer aplicativo Asodya.',
    'สร้างคำขอช่วยเหลือได้ทุกเมื่อที่ต้องการความช่วยเหลือเกี่ยวกับแอป Asodya',
  );
  String get createTicket =>
      _pick('Create Ticket', 'Criar Chamado', 'สร้างคำขอ');

  // Tickets Inbox & Filters
  String get ticketsTitle =>
      _pick('Support Tickets', 'Chamados de Suporte', 'รายการคำขอช่วยเหลือ');
  String get ticketsSubtitle => _pick(
    'Filter by status, category, or app and respond in real time.',
    'Filtre por status, categoria ou aplicativo e responda em tempo real.',
    'กรองตามสถานะ หมวดหมู่ หรือแอป และตอบกลับแบบเรียลไทม์',
  );

  String filteredOfTotal(int filtered, int total) => _pick(
    '$filtered of $total',
    '$filtered de $total',
    '$filtered จาก $total',
  );

  String get filterAll => _pick('All', 'Todos', 'ทั้งหมด');
  String get searchFilterHint => _pick(
    'Search subject, ID, or text...',
    'Buscar assunto, ID ou texto...',
    'ค้นหาหัวข้อ รหัส หรือข้อความ...',
  );
  String get clearSearch => _pick('Clear search', 'Limpar busca', 'ล้างคำค้นหา');
  String get categoryLabel => _pick('Category', 'Categoria', 'หมวดหมู่');
  String get allCategories =>
      _pick('All Categories', 'Todas as Categorias', 'ทุกหมวดหมู่');
  String get applicationLabel =>
      _pick('Application', 'Aplicativo', 'แอปพลิเคชัน');
  String get allApplications =>
      _pick('All Applications', 'Todos os Aplicativos', 'ทุกแอปพลิเคชัน');
  String get clearFilters =>
      _pick('Clear Filters', 'Limpar Filtros', 'ล้างตัวกรอง');

  String showingTicketsRange(int start, int end, int total) => _pick(
    'Showing $start-$end of $total tickets',
    'Exibindo $start-$end de $total chamados',
    'แสดง $start-$end จากทั้งหมด $total รายการ',
  );

  String get inboxEmptyTitle => _pick(
    'Your support inbox is empty',
    'Sua caixa de suporte esta vazia',
    'กล่องคำขอช่วยเหลือของคุณว่างอยู่',
  );
  String get inboxEmptyBody => _pick(
    'Submit a ticket when you encounter a bug, account question, or feature idea.',
    'Envie um chamado ao encontrar um erro, duvida de conta ou sugestao.',
    'ส่งคำขอเมื่อพบข้อผิดพลาด คำถามเกี่ยวกับบัญชี หรือข้อเสนอแนะ',
  );
  String get selectTicketTitle => _pick(
    'Select a ticket to view the thread',
    'Selecione um chamado para ver a conversa',
    'เลือกคำขอเพื่อดูรายละเอียดการสนทนา',
  );
  String get selectTicketBody => _pick(
    'Pick a conversation from the inbox on the left to inspect messages, attachments, and status.',
    'Escolha uma conversa na lista ao lado para ver mensagens, anexos e status.',
    'เลือกรายการสนทนาจากฝั่งซ้ายเพื่อดูข้อความ ไฟล์แนบ และสถานะ',
  );
  String get noMatchingTicketsTitle => _pick(
    'No matching tickets',
    'Nenhum chamado encontrado',
    'ไม่พบคำขอที่ตรงกัน',
  );
  String get noMatchingTicketsBody => _pick(
    'Adjust your status, category, application, or search filters.',
    'Ajuste os filtros de status, categoria, aplicativo ou busca.',
    'ปรับตัวกรองสถานะ หมวดหมู่ แอปพลิเคชัน หรือคำค้นหา',
  );
  String get noTicketsYetBody => _pick(
    'Create your first support ticket to get started.',
    'Crie seu primeiro chamado de suporte para comecar.',
    'สร้างคำขอช่วยเหลือแรกของคุณเพื่อเริ่มต้น',
  );

  // Thread Panel
  String get backToTickets =>
      _pick('Back to Tickets', 'Voltar aos Chamados', 'กลับสู่รายการคำขอ');
  String openedAt(String timestamp) => _pick(
    'Opened $timestamp',
    'Aberto em $timestamp',
    'เปิดเมื่อ $timestamp',
  );
  String get closeTicket =>
      _pick('Close Ticket', 'Fechar Chamado', 'ปิดคำขอ');
  String get reopenTicket =>
      _pick('Reopen Ticket', 'Reabrir Chamado', 'เปิดคำขออีกครั้ง');
  String get loadingConversationTitle => _pick(
    'Loading conversation',
    'Carregando conversa',
    'กำลังโหลดการสนทนา',
  );
  String get loadingConversationBody => _pick(
    'Fetching messages and attachment metadata.',
    'Buscando mensagens e metadados dos anexos.',
    'กำลังดึงข้อมูลข้อความและรายละเอียดไฟล์แนบ',
  );
  String get historyUnavailable => _pick(
    'Message history is temporarily unavailable. Try refreshing shortly.',
    'Historico de mensagens indisponivel no momento. Tente atualizar em instantes.',
    'ไม่สามารถดูประวัติข้อความได้ชั่วคราว โปรดลองรีเฟรชอีกครั้ง',
  );
  String get noMessagesTitle => _pick(
    'No messages recorded',
    'Nenhuma mensagem registrada',
    'ยังไม่มีข้อความในรายการนี้',
  );
  String get noMessagesBody => _pick(
    'Send a reply below to start the conversation.',
    'Envie uma resposta abaixo para iniciar a conversa.',
    'ส่งข้อความตอบกลับด้านล่างเพื่อเริ่มการสนทนา',
  );
  String get replyTitle => _pick('Reply', 'Responder', 'ตอบกลับ');
  String get closedTicketNotice => _pick(
    'This ticket is closed. Reopen the ticket if you need further assistance.',
    'Este chamado esta fechado. Reabra o chamado se precisar de mais ajuda.',
    'คำขอนี้ถูกปิดแล้ว เปิดคำขออีกครั้งหากต้องการความช่วยเหลือเพิ่มเติม',
  );
  String get replyHint => _pick(
    'Write a reply to support...',
    'Escreva uma resposta para o suporte...',
    'เขียนข้อความตอบกลับทีมช่วยเหลือ...',
  );
  String get replyRequiredError => _pick(
    'Enter a reply message before sending.',
    'Digite uma mensagem de resposta antes de enviar.',
    'กรุณากรอกข้อความตอบกลับก่อนส่ง',
  );
  String replyMaxLengthError(int max) => _pick(
    'Reply exceeds the maximum length of $max characters.',
    'A resposta excede o limite maximo de $max caracteres.',
    'ข้อความตอบกลับยาวเกินขีดจำกัด $max ตัวอักษร',
  );
  String get attachFile =>
      _pick('Attach File', 'Anexar Arquivo', 'แนบไฟล์');
  String get uploading => _pick('Uploading...', 'Enviando...', 'กำลังอัปโหลด...');
  String get sendReply =>
      _pick('Send Reply', 'Enviar Resposta', 'ส่งคำตอบ');
  String get readLabel => _pick('Read', 'Lida', 'อ่านแล้ว');
  String get unreadLabel => _pick('Unread', 'Nao lida', 'ยังไม่อ่าน');
  String get sentLabel => _pick('Sent', 'Enviada', 'ส่งแล้ว');
  String get ticketCreatedStatus => _pick(
    'Support ticket created.',
    'Chamado de suporte criado.',
    'สร้างคำขอช่วยเหลือเรียบร้อยแล้ว',
  );

  // Create Ticket
  String get createTicketTitle => _pick(
    'Create Support Ticket',
    'Criar Chamado de Suporte',
    'สร้างคำขอช่วยเหลือ',
  );
  String get createTicketSubtitle => _pick(
    'Share details about the app and issue so support staff can respond faster.',
    'Informe detalhes do aplicativo e do problema para agilizar o atendimento.',
    'ระบุรายละเอียดของแอปและปัญหาเพื่อให้ทีมงานช่วยตรวจสอบได้เร็วขึ้น',
  );
  String prefilledSourceApp(String appName) => _pick(
    'Prefilled source app: $appName',
    'Aplicativo de origem: $appName',
    'แอปต้นทางที่เลือกไว้: $appName',
  );
  String get priorityLabel => _pick('Priority', 'Prioridade', 'ความสำคัญ');
  String get subjectLabel =>
      _pick('Subject (optional)', 'Assunto (opcional)', 'หัวข้อ (ไม่บังคับ)');
  String get subjectHint => _pick(
    'Short summary of your request',
    'Resumo breve da sua solicitacao',
    'สรุปปัญหาหรือคำขอโดยย่อ',
  );
  String get descriptionLabel =>
      _pick('Description', 'Descricao', 'รายละเอียด');
  String get descriptionHint => _pick(
    'Explain what happened, steps to reproduce, or what you need help with.',
    'Explique o que aconteceu, como reproduzir ou como podemos ajudar.',
    'อธิบายสิ่งที่เกิดขึ้น ขั้นตอนการเกิดปัญหา หรือสิ่งที่ต้องการความช่วยเหลือ',
  );
  String get attachmentSizeHint => _pick(
    'Optional image or file, max 15 MiB.',
    'Imagem ou arquivo opcional, maximo 15 MiB.',
    'แนบรูปภาพหรือไฟล์เพิ่มเติมได้ ขนาดสูงสุด 15 MiB',
  );
  String get uploadingAttachment => _pick(
    'Uploading Attachment...',
    'Enviando Anexo...',
    'กำลังอัปโหลดไฟล์แนบ...',
  );
  String get submitTicket =>
      _pick('Submit Ticket', 'Enviar Chamado', 'ส่งคำขอ');
  String get viewTickets =>
      _pick('View Tickets', 'Ver Chamados', 'ดูรายการคำขอ');
  String get helpfulDetailsTitle =>
      _pick('Helpful details', 'Detalhes uteis', 'รายละเอียดที่เป็นประโยชน์');
  String get helpfulDetailsBody => _pick(
    'Include the page or action you ran, expected result, and screenshots up to 15 MiB.',
    'Inclua a pagina ou acao executada, resultado esperado e capturas de tela ate 15 MiB.',
    'ระบุหน้าหรือขั้นตอนที่ทำ ผลลัพธ์ที่คาดหวัง และภาพหน้าจอขนาดไม่เกิน 15 MiB',
  );
  String get descriptionRequiredError => _pick(
    'Describe the issue before submitting your ticket.',
    'Descreva o problema antes de enviar o chamado.',
    'กรุณาอธิบายปัญหาก่อนส่งคำขอ',
  );
  String messageMaxLengthError(int max) => _pick(
    'Message must not exceed $max characters.',
    'A mensagem nao deve exceder $max caracteres.',
    'ข้อความต้องไม่เกิน $max ตัวอักษร',
  );
  String subjectMaxLengthError(int max) => _pick(
    'Subject must not exceed $max characters.',
    'O assunto nao deve exceder $max caracteres.',
    'หัวข้อต้องไม่เกิน $max ตัวอักษร',
  );

  String statusLabel(String apiValue) {
    switch (apiValue) {
      case 'open':
        return _pick('Open', 'Aberto', 'เปิดอยู่');
      case 'pending':
        return _pick('Pending', 'Pendente', 'รอดำเนินการ');
      case 'resolved':
        return _pick('Resolved', 'Resolvido', 'แก้ไขแล้ว');
      case 'closed':
        return _pick('Closed', 'Fechado', 'ปิดแล้ว');
      default:
        return apiValue;
    }
  }

  String categoryName(String apiValue) {
    switch (apiValue) {
      case 'bug':
        return _pick('Bug Report', 'Erro', 'รายงานข้อผิดพลาด');
      case 'account':
        return _pick('Account', 'Conta', 'บัญชีผู้ใช้');
      case 'feature':
        return _pick('Feature Request', 'Sugestao', 'ขอฟีเจอร์ใหม่');
      case 'general':
        return _pick('General', 'Geral', 'ทั่วไป');
      default:
        return apiValue;
    }
  }

  String priorityName(String apiValue) {
    switch (apiValue) {
      case 'low':
        return _pick('Low', 'Baixa', 'ต่ำ');
      case 'normal':
        return _pick('Normal', 'Normal', 'ปกติ');
      case 'high':
        return _pick('High', 'Alta', 'สูง');
      case 'urgent':
        return _pick('Urgent', 'Urgente', 'ด่วนที่สุด');
      default:
        return apiValue;
    }
  }

  String senderName(String apiValue) {
    switch (apiValue) {
      case 'admin':
        return _pick('Support Staff', 'Equipe de Suporte', 'ทีมช่วยเหลือ');
      case 'user':
      default:
        return _pick('You', 'Voce', 'คุณ');
    }
  }
}
