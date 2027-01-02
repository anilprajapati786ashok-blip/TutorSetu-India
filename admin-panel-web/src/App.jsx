import React, { useState, useEffect } from 'react';

const API_BASE = 'https://api.tutorsetuindia.online/api/admin';
const AUTH_BASE = 'https://api.tutorsetuindia.online/api/auth';
const ROOT_API = 'https://api.tutorsetuindia.online/api';
const developerLinkedInUrl = '';

const normalizeTestCategory = (val) => {
  const s = String(val || 'MOCK_TEST').trim().toUpperCase().replace(/[\s-]+/g, '_');
  if (s === 'SUBJECT_WISE_TEST' || s === 'CHAPTER_WISE' || s === 'SUBJECT_WISE') return 'SUBJECT_WISE_TEST';
  if (s === 'PYQ_TEST' || s === 'PYQ' || s === 'PREVIOUS_YEAR') return 'PYQ_TEST';
  return 'MOCK_TEST';
};

const formatTestCategory = (val) => {
  const code = normalizeTestCategory(val);
  if (code === 'SUBJECT_WISE_TEST') return 'SUBJECT WISE TEST';
  if (code === 'PYQ_TEST') return 'PYQ TEST';
  return 'MOCK TEST';
};

const EXAM_TAXONOMY = {
  'Academic & Entrance': {
    'School Academics (Class 1 to 8)': {
      'Class 1 to 5': ['All Subjects', 'Maths & Science', 'English & Hindi'],
      'Class 6': ['All Subjects', 'Maths', 'Science', 'English & Social'],
      'Class 7': ['All Subjects', 'Maths', 'Science', 'English & Social'],
      'Class 8': ['All Subjects', 'Maths', 'Science', 'Olympiad Foundation'],
    },
    'Secondary School (Class 9 & 10)': {
      'Class 9': ['All Subjects', 'Maths & Science', 'Foundation (JEE/NEET)'],
      'Class 10 (Board)': ['CBSE Board', 'UP / State Board', 'ICSE Board', 'Foundation'],
    },
    'Senior Secondary (Class 11 & 12)': {
      'Class 11 — Science': ['PCM (Physics, Chemistry, Maths)', 'PCB (Physics, Chemistry, Biology)', 'PCMB'],
      'Class 11 — Commerce': ['Accountancy & Business', 'Economics & Maths', 'Complete Commerce'],
      'Class 11 — Arts / Humanities': ['History & Polity', 'Geography & Economics', 'Complete Arts'],
      'Class 12 (Board) — Science': ['PCM (Physics, Chemistry, Maths)', 'PCB (Physics, Chemistry, Biology)', 'PCMB'],
      'Class 12 (Board) — Commerce': ['Accountancy & Business', 'Economics & Maths', 'Complete Commerce'],
      'Class 12 (Board) — Arts / Humanities': ['History & Polity', 'Geography & Economics', 'Complete Arts'],
    },
    'Engineering Entrance (JEE)': {
      'JEE Main': ['Class 11 Batch', 'Class 12 Batch', 'Dropper / Target', 'Crash Course'],
      'JEE Advanced': ['Class 11 + 12 Integrated', 'Dropper / Target', 'Rank Booster'],
    },
    'Medical Entrance (NEET)': {
      'NEET UG': ['Class 11 Batch', 'Class 12 Batch', 'Dropper / Target', 'NCERT Booster'],
    },
    'CUET & University Entrance': {
      'CUET UG': ['Science Domain', 'Commerce Domain', 'Humanities Domain', 'General Test & Language'],
    },
  },
  'UPSC & State PCS': {
    'UPSC Civil Services (IAS/IPS)': {
      Prelims: ['Prelims'],
      'Mains (GS 1-4)': ['Mains (GS 1-4)'],
      CSAT: ['CSAT'],
      'Optional Subjects': ['Optional Subjects'],
      'Foundation Batch': ['Foundation Batch'],
    },
    UPPCS: { Prelims: ['Prelims'], Mains: ['Mains'], 'UP Special': ['UP Special'] },
    BPSC: { Prelims: ['Prelims'], Mains: ['Mains'], 'Bihar Special': ['Bihar Special'] },
    MPPSC: { Prelims: ['Prelims'], Mains: ['Mains'] },
    'RPSC / RAS': { Prelims: ['Prelims'], Mains: ['Mains'] },
    'NDA / CDS / CAPF': {
      'NDA Written': ['NDA Written'],
      CDS: ['CDS'],
      'CAPF AC': ['CAPF AC'],
      'SSB Interview': ['SSB Interview'],
    },
  },
  'One-Day Exams': {
    'SSC Exams': { 'SSC CGL': ['SSC CGL'], 'SSC CHSL': ['SSC CHSL'], 'SSC MTS': ['SSC MTS'], 'SSC GD': ['SSC GD'], 'SSC CPO': ['SSC CPO'] },
    'Police & Defence': { 'UP Police Constable': ['UP Police Constable'], 'UP Police SI': ['UP Police SI'], 'Delhi Police': ['Delhi Police'], 'Bihar Police': ['Bihar Police'], Agniveer: ['Agniveer'] },
    'Railways (RRB)': { 'RRB NTPC': ['RRB NTPC'], 'RRB Group D': ['RRB Group D'], 'RRB ALP': ['RRB ALP'], 'RRB JE': ['RRB JE'] },
    'Banking & Insurance': { 'IBPS PO / Clerk': ['IBPS PO / Clerk'], 'SBI PO / Clerk': ['SBI PO / Clerk'], 'RRB PO / Clerk': ['RRB PO / Clerk'], 'LIC AAO': ['LIC AAO'] },
    'Teaching Exams (TET/CTET)': { 'CTET Paper 1 & 2': ['CTET Paper 1 & 2'], UPTET: ['UPTET'], 'Super TET': ['Super TET'], 'KVS / NVS / DSSSB': ['KVS / NVS / DSSSB'] },
    'State UPSSSC / Others': { 'UPSSSC PET': ['UPSSSC PET'], 'UP Lekhpal': ['UP Lekhpal'], VDO: ['VDO'], 'RO / ARO': ['RO / ARO'] },
  },
};

const getTaxonomyState = (tabName, l1Name, l2Name, l3Name) => {
  const tabs = Object.keys(EXAM_TAXONOMY);
  const t = tabs.includes(tabName) ? tabName : tabs[0];
  const l1List = Object.keys(EXAM_TAXONOMY[t]);
  const l1 = l1List.includes(l1Name) ? l1Name : l1List[0];
  const l2List = Object.keys(EXAM_TAXONOMY[t][l1]);
  const l2 = l2List.includes(l2Name) ? l2Name : l2List[0];
  const l3List = EXAM_TAXONOMY[t][l1][l2] || [l2];
  const l3 = l3List.includes(l3Name) ? l3Name : l3List[0];
  return {
    taxTab: t,
    categoryName: l1,
    subCategoryName: l2,
    classGrade: l3 || l2,
    taxonomyPath: `${t} > ${l1} > ${l2}${l3 && l3 !== l2 ? ` > ${l3}` : ''}`,
    taxStage: l3,
    l1List,
    l2List,
    l3List,
  };
};

const parseTaxonomyToState = (item) => {
  if (item?.taxonomyPath && item.taxonomyPath.includes('>')) {
    const parts = item.taxonomyPath.split('>').map((s) => s.trim()).filter(Boolean);
    return getTaxonomyState(parts[0], parts[1], parts[2], parts[3] || parts[2]);
  }
  const tabs = Object.keys(EXAM_TAXONOMY);
  for (const t of tabs) {
    for (const l1 of Object.keys(EXAM_TAXONOMY[t])) {
      for (const l2 of Object.keys(EXAM_TAXONOMY[t][l1])) {
        if (l2.toLowerCase() === String(item?.subCategoryName || item?.classGrade || '').toLowerCase() ||
            l1.toLowerCase() === String(item?.categoryName || '').toLowerCase()) {
          return getTaxonomyState(t, l1, l2, item?.classGrade);
        }
      }
    }
  }
  return getTaxonomyState('Academic & Entrance');
};

const ROLE_TABS = {
  SuperAdmin: ['overview', 'aiStudio', 'premiumCatalog', 'categories', 'plans', 'moderation', 'unmatched', 'docs', 'users', 'payouts', 'complaints', 'promos', 'batches', 'notifications', 'audit', 'settings'],
  DocReviewer: ['overview', 'docs', 'users'],
  FinanceAdmin: ['overview', 'payouts', 'promos', 'audit'],
};

const isValidAdminSession = (token, user) => {
  if (!token || typeof token !== 'string') return false;
  const parts = token.split('.');
  if (parts.length !== 3) return false;
  try {
    const payload = JSON.parse(atob(parts[1].replace(/-/g, '+').replace(/_/g, '/')));
    if (payload.exp && Date.now() >= payload.exp * 1000) return false;
    const roleClaim =
      payload['http://schemas.microsoft.com/ws/2008/06/identity/claims/role'] ||
      payload.role ||
      user?.role;
    return roleClaim === 'Admin';
  } catch {
    return false;
  }
};

export default function App() {
  const [adminUser, setAdminUser] = useState(() => {
    try { return JSON.parse(localStorage.getItem('admin_user') || 'null'); } catch { return null; }
  });
  const [adminToken, setAdminToken] = useState(() => {
    const tok = localStorage.getItem('admin_jwt') || '';
    let usr = null;
    try { usr = JSON.parse(localStorage.getItem('admin_user') || 'null'); } catch { usr = null; }
    if (!isValidAdminSession(tok, usr)) {
      localStorage.removeItem('admin_jwt');
      localStorage.removeItem('admin_user');
      return '';
    }
    return tok;
  });
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);

  // Login & Forgot Password State
  const [loginEmail, setLoginEmail] = useState('anilprajapati786ashok@gmail.com');
  const [loginPassword, setLoginPassword] = useState('');
  const [authMode, setAuthMode] = useState('login'); // 'login' | 'forgot'
  const [forgotOtpSent, setForgotOtpSent] = useState(false);
  const [forgotOtp, setForgotOtp] = useState('');
  const [forgotNewPass, setForgotNewPass] = useState('');
  const [authError, setAuthError] = useState('');
  const [authMsg, setAuthMsg] = useState('');
  const [authLoading, setAuthLoading] = useState(false);

  // Change Password State (inside Settings)
  const [cpMode, setCpMode] = useState('password'); // 'password' | 'otp'
  const [cpCurrent, setCpCurrent] = useState('');
  const [cpOtpSent, setCpOtpSent] = useState(false);
  const [cpOtp, setCpOtp] = useState('');
  const [cpNew, setCpNew] = useState('');

  const [adminRole, setAdminRole] = useState('SuperAdmin');
  const [tab, setTab] = useState('overview');
  const [loading, setLoading] = useState(false);
  const [alertMsg, setAlertMsg] = useState('');

  // Platform Settings State
  const [platformSettings, setPlatformSettings] = useState({
    active_subjects: '',
    active_classes: '',
    active_cities: '',
    default_commission_pct: '0',
    replacement_guarantee_days: '14',
    student_referral_reward: '0',
    teacher_referral_reward: '0',
  });

  // Content Moderation State
  const [moderation, setModeration] = useState({
    batches: [],
    studyMaterials: [],
    mockTests: [],
    comments: [],
  });
  const [modSubTab, setModSubTab] = useState('batches');

  // Catalog Categories & Student Premium Plans (Admin Controlled)
  const [catalogCats, setCatalogCats] = useState([]);
  const [newCat, setNewCat] = useState({ parentName: 'One-Day Exams', subName: '', subjectsCsv: '' });

  const [premiumPlans, setPremiumPlans] = useState([]);
  const [newPlan, setNewPlan] = useState({ planName: '', targetRole: 'Student', durationMonths: 1, price: 0, allowsUnlimitedTeacherChat: true, featuresSummary: '' });

  // AI Studio Control State
  const [aiStudioData, setAiStudioData] = useState({
    kpis: { activeTeachers: 0, totalGenerations: 0, pendingRequests: 0, expiringSoon: 0 },
    teachers: [],
    requests: [],
    logs: [],
  });
  const [aiSearch, setAiSearch] = useState('');

  // Premium Catalog & Payouts Queue State
  const [premiumCatalog, setPremiumCatalog] = useState({
    premiumBatches: [],
    teacherBatches: [],
    pendingBatches: [],
    premiumTests: [],
    teacherTests: [],
    pendingTests: [],
    deletedBatches: [],
    deletedTests: [],
  });
  const [taxonomyData, setTaxonomyData] = useState({ nodes: [], tree: [], deletedNodes: [] });
  const [expandedTreeIds, setExpandedTreeIds] = useState({});
  const [showDeletedTaxNodes, setShowDeletedTaxNodes] = useState(false);
  const [taxNodeForm, setTaxNodeForm] = useState({
    id: null,
    parentId: '',
    name: '',
    scope: 'BOTH',
    thumbnailUrl: '',
    accentColor: '#FF6B00',
    sortOrder: 0,
    isActive: true,
  });
  const [savingTaxNode, setSavingTaxNode] = useState(false);
  const [payoutsQueue, setPayoutsQueue] = useState([]);
  const [newPremBatch, setNewPremBatch] = useState({
    title: '',
    subject: 'Mathematics',
    ...getTaxonomyState('Academic & Entrance', 'Secondary School (Class 9 & 10)', 'Class 10 (Board)', 'CBSE Board'),
    thumbnailUrl: '',
    monthlyFee: 499,
    originalPrice: '',
    isFree: false,
    isActive: true,
    scheduleText: 'Recorded + Live',
    targetAudience: 'student',
    commissionPercent: 10,
  });
  const [newPremTest, setNewPremTest] = useState({
    title: '',
    subject: 'General',
    ...getTaxonomyState('One-Day Exams', 'SSC Exams', 'SSC CGL', 'SSC CGL'),
    testType: 'MOCK_TEST',
    thumbnailUrl: '',
    durationMinutes: 30,
    totalMarks: 50,
    validityDays: 180,
    languageLabel: 'Bilingual (EN/HI)',
    price: 99,
    originalPrice: '',
    isFree: false,
    isActive: true,
    targetAudience: 'student',
    commissionPercent: 10,
  });
  const [premTestPdfFile, setPremTestPdfFile] = useState(null);
  const [tsFolderForm, setTsFolderForm] = useState({ id: null, folderName: '', description: '', thumbnailUrl: '', sortOrder: 0 });
  const [tsChildTestForm, setTsChildTestForm] = useState({ id: null, folderId: null, title: '', subject: 'General', testType: 'MOCK_TEST', durationMinutes: 30, totalMarks: 50, isFreePreview: false, thumbnailUrl: '', pdfFile: null });
  const [batchFolderForm, setBatchFolderForm] = useState({ id: null, folderName: '', description: '', thumbnailUrl: '', sortOrder: 0 });
  const [batchItemForm, setBatchItemForm] = useState({ id: null, folderId: null, title: '', itemType: 'Video', youtubeUrl: '', fileUrl: '', durationMinutes: 45, isFreePreview: false, thumbnailUrl: '' });
  const [savingBatchItem, setSavingBatchItem] = useState(false);
  const [savingTsItem, setSavingTsItem] = useState(false);
  const [uploadingThumb, setUploadingThumb] = useState(false);
  const [creatingPremTest, setCreatingPremTest] = useState(false);
  const [extractingTestId, setExtractingTestId] = useState(null);

  // Teacher Full History & Archive Drawer State
  const [teacherHistory, setTeacherHistory] = useState(null);
  const [teacherHistoryLoading, setTeacherHistoryLoading] = useState(false);
  const [teacherHistoryFilter, setTeacherHistoryFilter] = useState('all');

  // Notifications & Editable Auto-Message Templates State
  const [notifTemplates, setNotifTemplates] = useState([]);
  const [notifSentHistory, setNotifSentHistory] = useState([]);
  const [notifForm, setNotifForm] = useState({ targetRole: 'all', userId: '', title: '', message: '', type: 'news' });
  const [sendingNotif, setSendingNotif] = useState(false);

  // Overview Data
  const [overview, setOverview] = useState({
    totalStudents: 0,
    verifiedTeachers: 0,
    pendingTeachers: 0,
    activeConnections: 0,
    platformCommissionMonthly: 0,
    leadConversionRate: 0,
    cityAnalytics: [],
    subjectAnalytics: [],
    monthlyRevenueTrend: [],
    demandSupplyBreakdown: [],
  });

  // Unmatched Requirements
  const [unmatched, setUnmatched] = useState([]);

  // Documents Queue
  const [docs, setDocs] = useState([]);

  // Users Management
  const [users, setUsers] = useState([]);
  const [userSearch, setUserSearch] = useState('');
  const [userRoleFilter, setUserRoleFilter] = useState('');

  // Payouts
  const [payouts, setPayouts] = useState([]);

  // Complaints & Replacements
  const [complaints, setComplaints] = useState([]);

  // Promo Codes
  const [promos, setPromos] = useState([]);

  // Batches Monitor
  const [batches, setBatches] = useState([]);

  // Audit Logs
  const [auditLogs, setAuditLogs] = useState([]);

  // Admin UPI / QR & Manual Payment Proofs State
  const [adminPaySettings, setAdminPaySettings] = useState({
    paymentQrUrl: '',
    paymentUpiId: '',
    paymentPhone: '',
    paymentApprovalMessage: 'Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega.',
  });
  const [paymentProofs, setPaymentProofs] = useState([]);
  const [proofFilter, setProofFilter] = useState('Admin'); // 'Admin' | 'TeacherCommission' | 'Teacher'
  const [uploadingAdminQr, setUploadingAdminQr] = useState(false);

  // Modals state
  const [activeModal, setActiveModal] = useState(null); // 'assign' | 'docReview' | 'userStatus' | 'settlePayout' | 'addPromo' | 'resolveComplaint' | 'viewProofScreenshot'
  const [modalData, setModalData] = useState({});

  const showNotification = (msg) => {
    setAlertMsg(msg);
    setTimeout(() => setAlertMsg(''), 4000);
  };

  const handleAdminLogout = () => {
    localStorage.removeItem('admin_jwt');
    localStorage.removeItem('admin_user');
    setAdminToken('');
    setAdminUser(null);
    setMobileMenuOpen(false);
  };

  const authFetch = async (url, options = {}) => {
    const token = adminToken || localStorage.getItem('admin_jwt') || '';
    const res = await fetch(url, {
      ...options,
      headers: {
        ...(options.headers || {}),
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
    });
    if (res.status === 401) {
      handleAdminLogout();
      setAuthError('Session expired. Please sign in again.');
    }
    return res;
  };

  const handleAdminLogin = async (e) => {
    e.preventDefault();
    setAuthError('');
    setAuthMsg('');
    setAuthLoading(true);
    try {
      const res = await fetch(`${AUTH_BASE}/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: loginEmail.trim(), password: loginPassword, role: 'Admin', expectedRole: 'Admin' }),
      });
      const data = await res.json();
      if (!res.ok) {
        setAuthError(data.message || 'Invalid email or password.');
        setAuthLoading(false);
        return;
      }
      if (data.user?.role !== 'Admin') {
        setAuthError('Access denied. Only Admin accounts may access the Operations Console.');
        setAuthLoading(false);
        return;
      }
      localStorage.setItem('admin_jwt', data.token);
      localStorage.setItem('admin_user', JSON.stringify(data.user));
      setAdminToken(data.token);
      setAdminUser(data.user);
      setLoginPassword('');
    } catch (_) {
      setAuthError('Unable to reach TutorSetu API server.');
    } finally {
      setAuthLoading(false);
    }
  };

  const handleForgotSendOtp = async () => {
    setAuthError('');
    setAuthMsg('');
    setAuthLoading(true);
    try {
      const res = await fetch(`${AUTH_BASE}/send-email-otp`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: loginEmail.trim(), purpose: 'ForgotPassword', role: 'Admin' }),
      });
      const data = await res.json();
      if (!res.ok) {
        setAuthError(data.message || 'Failed to send OTP.');
      } else {
        setForgotOtpSent(true);
        setAuthMsg(data.message || 'Brevo Email OTP sent!');
      }
    } catch (_) {
      setAuthError('Unable to reach server.');
    } finally {
      setAuthLoading(false);
    }
  };

  const handleForgotReset = async (e) => {
    e.preventDefault();
    setAuthError('');
    setAuthMsg('');
    setAuthLoading(true);
    try {
      const res = await fetch(`${AUTH_BASE}/reset-password-otp`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: loginEmail.trim(), otpCode: forgotOtp.trim(), newPassword: forgotNewPass, role: 'Admin' }),
      });
      const data = await res.json();
      if (!res.ok) {
        setAuthError(data.message || 'Invalid or expired OTP.');
      } else {
        setAuthMsg('Password set successfully! You can now sign in.');
        setAuthMode('login');
        setForgotOtpSent(false);
        setForgotOtp('');
        setForgotNewPass('');
      }
    } catch (_) {
      setAuthError('Unable to reach server.');
    } finally {
      setAuthLoading(false);
    }
  };

  const handleSendChangePassOtp = async () => {
    const email = adminUser?.email || loginEmail;
    try {
      const res = await authFetch(`${AUTH_BASE}/send-email-otp`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email, purpose: 'ChangePassword' }),
      });
      const data = await res.json();
      if (res.ok) {
        setCpOtpSent(true);
        showNotification(data.message || `OTP sent to ${email}`);
      } else {
        showNotification(data.message || 'Failed to send OTP');
      }
    } catch (_) {
      showNotification('Unable to send OTP.');
    }
  };

  const handleChangePassword = async (e) => {
    e.preventDefault();
    if (!cpNew || cpNew.length < 6) {
      showNotification('New password must be at least 6 characters.');
      return;
    }
    try {
      const res = await authFetch(`${AUTH_BASE}/change-password`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          currentPassword: cpMode === 'password' ? cpCurrent : null,
          otpCode: cpMode === 'otp' ? cpOtp.trim() : null,
          newPassword: cpNew,
        }),
      });
      const data = await res.json();
      if (res.ok) {
        setCpCurrent('');
        setCpOtp('');
        setCpNew('');
        setCpOtpSent(false);
        showNotification(data.message || 'Admin password updated successfully!');
      } else {
        showNotification(data.message || 'Failed to update password.');
      }
    } catch (_) {
      showNotification('Unable to reach server.');
    }
  };

  // Initial Fetch (runs whenever adminToken becomes active)
  useEffect(() => {
    if (!isValidAdminSession(adminToken, adminUser)) return;
    loadAll();
  }, [adminToken]);

  const loadAll = async () => {
    await Promise.all([
      fetchOverview(),
      fetchSettings(),
      fetchCatalogAndPlans(),
      fetchContentModeration(),
      fetchUsers(),
      fetchDocuments(),
      fetchUnmatched(),
      fetchPayouts(),
      fetchComplaints(),
      fetchPromos(),
      fetchBatches(),
      fetchAuditLogs(),
      fetchAdminPaySettings(),
      fetchPaymentProofs(),
      fetchAiStudio(),
      fetchPremiumCatalog(),
      fetchTaxonomyTree(),
      fetchPayoutsQueue(),
    ]);
  };

  const fetchTaxonomyTree = async () => {
    try {
      const res = await authFetch(`${API_BASE}/catalog/taxonomy-nodes?includeDeleted=true`);
      if (res.ok) {
        const d = await res.json();
        setTaxonomyData({
          nodes: d.nodes || [],
          tree: d.tree || [],
          deletedNodes: d.deletedNodes || [],
        });
      }
    } catch (_) {}
  };

  const resolveMediaUrl = (u) => {
    if (!u) return '';
    const s = String(u).trim();
    if (s.startsWith('/uploads')) return `https://api.tutorsetuindia.online${s}`;
    return s;
  };

  const fetchPremiumCatalog = async () => {
    try {
      const res = await authFetch(`${API_BASE}/premium-catalog`);
      if (res.ok) setPremiumCatalog(await res.json());
    } catch (_) {}
  };

  const refreshAndSyncModalBatch = async (batchId) => {
    const catRes = await authFetch(`${API_BASE}/premium-catalog`);
    if (catRes.ok) {
      const catJson = await catRes.json();
      setPremiumCatalog(catJson);
      const refreshed = [...(catJson.premiumBatches || []), ...(catJson.teacherBatches || [])].find((x) => x.id === batchId);
      if (refreshed) setModalData(refreshed);
    }
  };

  const fetchPayoutsQueue = async () => {
    try {
      const res = await authFetch(`${API_BASE}/payouts-queue`);
      if (res.ok) {
        const d = await res.json();
        if (Array.isArray(d)) setPayoutsQueue(d);
      }
    } catch (_) {}
  };

  const handleUploadThumbnailFile = async (file, onSuccess) => {
    if (!file) return;
    setUploadingThumb(true);
    try {
      const fd = new FormData();
      fd.append('file', file);
      fd.append('category', 'materials');
      const res = await authFetch(`${ROOT_API}/upload?categoryQuery=materials`, { method: 'POST', body: fd });
      const data = await res.json().catch(() => ({}));
      if (res.ok && data.url) {
        onSuccess(data.url);
        showNotification('Thumbnail uploaded!');
      } else {
        showNotification(data.message || 'Thumbnail upload failed.');
      }
    } catch (_) {
      showNotification('Thumbnail upload failed.');
    } finally {
      setUploadingThumb(false);
    }
  };

  const renderTaxonomySelects = (obj, setter, scopeFilter = 'BOTH') => {
    const filterTreeByScope = (nodes) => {
      if (!Array.isArray(nodes)) return [];
      return nodes
        .filter((n) => n.isActive !== false && (scopeFilter === 'BOTH' || n.scope === 'BOTH' || n.scope === scopeFilter))
        .map((n) => ({ ...n, children: filterTreeByScope(n.children || []) }));
    };

    const liveRoots = filterTreeByScope(taxonomyData.tree);
    if (liveRoots.length === 0) {
      const cur = getTaxonomyState(obj.taxTab, obj.categoryName, obj.subCategoryName, obj.taxStage || obj.classGrade);
      return (
        <>
          <select className="input-control" value={cur.taxTab} onChange={(e) => setter({ ...obj, ...getTaxonomyState(e.target.value) })}>
            {Object.keys(EXAM_TAXONOMY).map((t) => <option key={t} value={t}>{t}</option>)}
          </select>
          <select className="input-control" value={cur.categoryName} onChange={(e) => setter({ ...obj, ...getTaxonomyState(cur.taxTab, e.target.value) })}>
            {cur.l1List.map((l1) => <option key={l1} value={l1}>{l1}</option>)}
          </select>
          <select className="input-control" value={cur.subCategoryName} onChange={(e) => setter({ ...obj, ...getTaxonomyState(cur.taxTab, cur.categoryName, e.target.value) })}>
            {cur.l2List.map((l2) => <option key={l2} value={l2}>{l2}</option>)}
          </select>
          <select className="input-control" value={cur.taxStage} onChange={(e) => setter({ ...obj, ...getTaxonomyState(cur.taxTab, cur.categoryName, cur.subCategoryName, e.target.value) })}>
            {cur.l3List.map((l3) => <option key={l3} value={l3}>{l3}</option>)}
          </select>
        </>
      );
    }

    const parts = String(obj.taxonomyPath || '').split('>').map((s) => s.trim()).filter(Boolean);
    const levels = [];
    let currentOptions = liveRoots;
    let depth = 0;
    while (currentOptions.length > 0 && depth < 8) {
      const targetName = parts[depth] || (depth === 1 ? obj.categoryName : depth === 2 ? obj.subCategoryName : depth === 3 ? obj.classGrade : '');
      const selected = currentOptions.find((n) => n.name.toLowerCase() === String(targetName || '').toLowerCase()) || currentOptions[0];
      levels.push({ options: currentOptions, selected });
      currentOptions = selected.children || [];
      depth += 1;
    }

    const applyPathFromChain = (chainNodes) => {
      const names = chainNodes.map((n) => n.name);
      setter({
        ...obj,
        taxTab: names[0] || '',
        categoryName: names[1] || names[0] || '',
        subCategoryName: names[2] || names[1] || names[0] || '',
        classGrade: names[names.length - 1] || '',
        taxStage: names[names.length - 1] || '',
        taxonomyPath: names.join(' > '),
      });
    };

    const handleSelectAtDepth = (lvlIdx, chosenId) => {
      const chosen = levels[lvlIdx].options.find((n) => String(n.id) === String(chosenId));
      if (!chosen) return;
      const newChain = [...levels.slice(0, lvlIdx).map((l) => l.selected), chosen];
      let cursor = chosen;
      let guard = 0;
      while (cursor.children && cursor.children.length > 0 && guard++ < 8) {
        cursor = cursor.children[0];
        newChain.push(cursor);
      }
      applyPathFromChain(newChain);
    };

    return (
      <>
        {levels.map((lvl, idx) => (
          <select
            key={`dyn-tax-${idx}`}
            className="input-control"
            value={lvl.selected.id}
            onChange={(e) => handleSelectAtDepth(idx, e.target.value)}
          >
            {lvl.options.map((n) => (
              <option key={n.id} value={n.id}>{n.name}</option>
            ))}
          </select>
        ))}
      </>
    );
  };

  const handleSaveTaxNode = async (e) => {
    e.preventDefault();
    if (!taxNodeForm.name.trim()) return;
    setSavingTaxNode(true);
    try {
      const payload = {
        parentId: taxNodeForm.parentId ? Number(taxNodeForm.parentId) : null,
        name: taxNodeForm.name.trim(),
        scope: taxNodeForm.scope || 'BOTH',
        thumbnailUrl: taxNodeForm.thumbnailUrl.trim() || null,
        accentColor: taxNodeForm.accentColor || '#FF6B00',
        sortOrder: Number(taxNodeForm.sortOrder || 0),
        isActive: taxNodeForm.isActive !== false,
      };
      const url = taxNodeForm.id
        ? `${API_BASE}/catalog/taxonomy-nodes/${taxNodeForm.id}/update`
        : `${API_BASE}/catalog/taxonomy-nodes`;
      const res = await authFetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      const data = await res.json().catch(() => ({}));
      if (res.ok) {
        showNotification(data.message || 'Folder saved!');
        setActiveModal(null);
        fetchTaxonomyTree();
      } else {
        showNotification(data.message || 'Failed to save folder.');
      }
    } finally {
      setSavingTaxNode(false);
    }
  };

  const handleToggleTaxNodeActive = async (node) => {
    const res = await authFetch(`${API_BASE}/catalog/taxonomy-nodes/${node.id}/update`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        parentId: node.parentId,
        name: node.name,
        scope: node.scope,
        thumbnailUrl: node.thumbnailUrl,
        accentColor: node.accentColor,
        sortOrder: node.sortOrder,
        isActive: !node.isActive,
      }),
    });
    if (res.ok) {
      showNotification(`Folder ${!node.isActive ? 'enabled' : 'disabled'}.`);
      fetchTaxonomyTree();
    }
  };

  const handleMoveTaxNode = async (siblings, index, dir) => {
    const targetIdx = index + dir;
    if (targetIdx < 0 || targetIdx >= siblings.length) return;
    const reordered = [...siblings];
    const tmp = reordered[index];
    reordered[index] = reordered[targetIdx];
    reordered[targetIdx] = tmp;
    const items = reordered.map((n, i) => ({ id: n.id, sortOrder: i + 1 }));
    const res = await authFetch(`${API_BASE}/catalog/taxonomy-nodes/reorder`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ items }),
    });
    if (res.ok) fetchTaxonomyTree();
  };

  const handleDeleteTaxNode = async (node) => {
    if (!window.confirm(`Delete folder "${node.name}"?`)) return;
    let res = await authFetch(`${API_BASE}/catalog/taxonomy-nodes/${node.id}/delete`, { method: 'POST' });
    if (res.status === 409) {
      const warn = await res.json().catch(() => ({}));
      if (!window.confirm(`${warn.message || 'This folder has sub-folders.'}\n\nDelete this folder AND all its sub-folders?`)) return;
      res = await authFetch(`${API_BASE}/catalog/taxonomy-nodes/${node.id}/delete?cascade=true`, { method: 'POST' });
    }
    const data = await res.json().catch(() => ({}));
    if (res.ok) {
      showNotification(data.message || 'Folder deleted.');
      fetchTaxonomyTree();
    } else {
      showNotification(data.message || 'Delete failed.');
    }
  };

  const handleRestoreTaxNode = async (nodeId) => {
    const res = await authFetch(`${API_BASE}/catalog/taxonomy-nodes/${nodeId}/restore`, { method: 'POST' });
    if (res.ok) {
      showNotification('Folder restored!');
      fetchTaxonomyTree();
    }
  };

  const renderTaxonomyTreeNode = (node, siblings, idx, depth = 0) => {
    const children = node.children || [];
    const hasChildren = children.length > 0;
    const isExpanded = expandedTreeIds[node.id] ?? depth === 0;
    const scopeBadge = node.scope === 'BATCH' ? 'Batches Only' : node.scope === 'TEST_SERIES' ? 'Test Series Only' : 'Both';
    const thumb = resolveMediaUrl(node.thumbnailUrl);

    return (
      <div key={`tn-${node.id}`} style={{ marginLeft: depth > 0 ? '20px' : 0, borderLeft: depth > 0 ? '2px solid #e2e8f0' : 'none', paddingLeft: depth > 0 ? '10px' : 0, marginTop: '6px' }}>
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: '8px', padding: '8px 10px', borderRadius: '8px', background: node.isActive ? (depth === 0 ? '#eff6ff' : '#f8fafc') : '#fef2f2', border: '1px solid #e2e8f0' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: '8px', flexWrap: 'wrap' }}>
            <button
              type="button"
              className="btn btn-outline btn-sm"
              style={{ padding: '2px 7px', minWidth: '28px' }}
              onClick={() => setExpandedTreeIds((p) => ({ ...p, [node.id]: !isExpanded }))}
              title={hasChildren ? (isExpanded ? 'Collapse' : 'Expand') : 'No sub-folders'}
            >
              {hasChildren ? (isExpanded ? '▾' : '▸') : '•'}
            </button>
            {thumb ? (
              <img src={thumb} alt="" style={{ width: '26px', height: '26px', borderRadius: '6px', objectFit: 'cover' }} />
            ) : (
              <span>{depth === 0 ? '🗂️' : depth === 1 ? '📁' : '📂'}</span>
            )}
            <strong style={{ color: '#0a1f5c', fontSize: '13.5px' }}>{node.name}</strong>
            <span className="badge badge-blue" style={{ fontSize: '10.5px' }}>{scopeBadge}</span>
            {!node.isActive && <span className="badge badge-red" style={{ fontSize: '10.5px' }}>Hidden</span>}
            <small style={{ color: '#64748b' }}>({children.length} sub)</small>
          </div>
          <div style={{ display: 'flex', gap: '4px', flexWrap: 'wrap' }}>
            <button
              type="button"
              className="btn btn-orange btn-sm"
              onClick={() => {
                setTaxNodeForm({ id: null, parentId: String(node.id), name: '', scope: node.scope || 'BOTH', thumbnailUrl: '', accentColor: '#1652E6', sortOrder: children.length + 1, isActive: true });
                openModal('taxNodeModal', node);
              }}
            >
              + Sub-Folder
            </button>
            <button
              type="button"
              className="btn btn-outline btn-sm"
              onClick={() => {
                setTaxNodeForm({ id: node.id, parentId: node.parentId ? String(node.parentId) : '', name: node.name, scope: node.scope || 'BOTH', thumbnailUrl: node.thumbnailUrl || '', accentColor: node.accentColor || '#FF6B00', sortOrder: node.sortOrder || 0, isActive: node.isActive !== false });
                openModal('taxNodeModal', node);
              }}
            >
              Edit
            </button>
            <button type="button" className="btn btn-outline btn-sm" disabled={idx === 0} onClick={() => handleMoveTaxNode(siblings, idx, -1)} title="Move Up">↑</button>
            <button type="button" className="btn btn-outline btn-sm" disabled={idx === siblings.length - 1} onClick={() => handleMoveTaxNode(siblings, idx, 1)} title="Move Down">↓</button>
            <button type="button" className="btn btn-outline btn-sm" onClick={() => handleToggleTaxNodeActive(node)}>{node.isActive ? 'Disable' : 'Enable'}</button>
            <button type="button" className="btn btn-reject btn-sm" onClick={() => handleDeleteTaxNode(node)}>Delete</button>
          </div>
        </div>
        {hasChildren && isExpanded && (
          <div>
            {children.map((ch, cIdx) => renderTaxonomyTreeNode(ch, children, cIdx, depth + 1))}
          </div>
        )}
      </div>
    );
  };

  const handleSaveBatchFolder = async (batchId, e) => {
    e.preventDefault();
    if (!batchFolderForm.folderName.trim()) return;
    setSavingBatchItem(true);
    try {
      const url = batchFolderForm.id
        ? `${API_BASE}/premium-catalog/batches/folders/${batchFolderForm.id}/update`
        : `${API_BASE}/premium-catalog/batches/${batchId}/folders`;
      const res = await authFetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          folderName: batchFolderForm.folderName.trim(),
          description: batchFolderForm.description.trim() || null,
          thumbnailUrl: batchFolderForm.thumbnailUrl.trim() || null,
          sortOrder: Number(batchFolderForm.sortOrder || 0),
        }),
      });
      if (res.ok) {
        showNotification(batchFolderForm.id ? 'Subject folder updated!' : 'Subject folder created!');
        setBatchFolderForm({ id: null, folderName: '', description: '', thumbnailUrl: '', sortOrder: 0 });
        await refreshAndSyncModalBatch(batchId);
      }
    } finally {
      setSavingBatchItem(false);
    }
  };

  const handleMoveBatchFolder = async (batchId, folders, index, dir) => {
    const targetIdx = index + dir;
    if (targetIdx < 0 || targetIdx >= folders.length) return;
    const reordered = [...folders];
    const tmp = reordered[index];
    reordered[index] = reordered[targetIdx];
    reordered[targetIdx] = tmp;
    const res = await authFetch(`${API_BASE}/premium-catalog/batches/folders/reorder`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ items: reordered.map((f, i) => ({ id: f.id, sortOrder: i + 1 })) }),
    });
    if (res.ok) await refreshAndSyncModalBatch(batchId);
  };

  const handleDeleteBatchFolder = async (batchId, folderId) => {
    if (!window.confirm('Delete this subject folder and its classes/items?')) return;
    const res = await authFetch(`${API_BASE}/premium-catalog/batches/folders/${folderId}/delete`, { method: 'POST' });
    if (res.ok) {
      showNotification('Batch folder deleted.');
      await refreshAndSyncModalBatch(batchId);
    }
  };

  const handleSaveBatchItem = async (batchId, e) => {
    e.preventDefault();
    if (!batchItemForm.title.trim() || !batchItemForm.folderId) return;
    setSavingBatchItem(true);
    try {
      const url = batchItemForm.id
        ? `${API_BASE}/premium-catalog/items/${batchItemForm.id}/update`
        : `${API_BASE}/premium-catalog/folders/${batchItemForm.folderId}/items`;
      const res = await authFetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          title: batchItemForm.title.trim(),
          itemType: batchItemForm.itemType || 'Video',
          youtubeUrl: batchItemForm.youtubeUrl.trim() || null,
          fileUrl: batchItemForm.fileUrl.trim() || null,
          durationMinutes: Number(batchItemForm.durationMinutes || 45),
          isFreePreview: Boolean(batchItemForm.isFreePreview),
          thumbnailUrl: batchItemForm.thumbnailUrl.trim() || null,
        }),
      });
      if (res.ok) {
        showNotification(batchItemForm.id ? 'Lecture/item updated!' : 'Lecture/item added!');
        setBatchItemForm({ id: null, folderId: null, title: '', itemType: 'Video', youtubeUrl: '', fileUrl: '', durationMinutes: 45, isFreePreview: false, thumbnailUrl: '' });
        await refreshAndSyncModalBatch(batchId);
      }
    } finally {
      setSavingBatchItem(false);
    }
  };

  const handleDeleteBatchItem = async (batchId, itemId) => {
    if (!window.confirm('Delete this lecture / item?')) return;
    const res = await authFetch(`${API_BASE}/premium-catalog/items/${itemId}/delete`, { method: 'POST' });
    if (res.ok) {
      showNotification('Item deleted.');
      await refreshAndSyncModalBatch(batchId);
    }
  };

  const handleTogglePremActive = async (kind, id) => {
    const endpoint = kind === 'batch'
      ? `${API_BASE}/premium-catalog/batches/${id}/toggle-active`
      : `${API_BASE}/premium-catalog/mock-tests/${id}/toggle-active`;
    const res = await authFetch(endpoint, { method: 'POST' });
    if (res.ok) {
      const d = await res.json().catch(() => ({}));
      showNotification(d.message || 'Status updated.');
      fetchPremiumCatalog();
    }
  };

  const handleDeletePremItem = async (kind, id) => {
    if (!window.confirm(`Delete this ${kind === 'batch' ? 'Batch' : 'Test Series'}? You can restore it from the Deleted Archive.`)) return;
    const endpoint = kind === 'batch'
      ? `${API_BASE}/premium-catalog/batches/${id}/delete`
      : `${API_BASE}/premium-catalog/mock-tests/${id}/delete`;
    const res = await authFetch(endpoint, { method: 'POST' });
    if (res.ok) {
      showNotification('Moved to deleted archive.');
      fetchPremiumCatalog();
    }
  };

  const handleRestorePremItem = async (kind, id) => {
    const endpoint = kind === 'batch'
      ? `${API_BASE}/premium-catalog/batches/${id}/restore`
      : `${API_BASE}/premium-catalog/mock-tests/${id}/restore`;
    const res = await authFetch(endpoint, { method: 'POST' });
    if (res.ok) {
      showNotification('Restored!');
      fetchPremiumCatalog();
    }
  };

  const refreshAndSyncModalSeries = async (seriesId) => {
    const catRes = await authFetch(`${API_BASE}/premium-catalog`);
    if (catRes.ok) {
      const catJson = await catRes.json();
      setPremiumCatalog(catJson);
      const refreshed = [...(catJson.premiumTests || []), ...(catJson.teacherTests || [])].find((x) => x.id === seriesId);
      if (refreshed) setModalData(refreshed);
    }
  };

  const handleCreateTsFolder = async (seriesId, e) => {
    e.preventDefault();
    if (!tsFolderForm.folderName.trim()) return;
    setSavingTsItem(true);
    try {
      const url = tsFolderForm.id
        ? `${API_BASE}/premium-catalog/test-series/folders/${tsFolderForm.id}/update`
        : `${API_BASE}/premium-catalog/test-series/${seriesId}/folders`;
      const res = await authFetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          folderName: tsFolderForm.folderName.trim(),
          description: (tsFolderForm.description || '').trim() || null,
          thumbnailUrl: (tsFolderForm.thumbnailUrl || '').trim() || null,
          sortOrder: Number(tsFolderForm.sortOrder || 0),
        }),
      });
      if (res.ok) {
        showNotification(tsFolderForm.id ? 'Test Series folder updated!' : 'Test Series folder created!');
        setTsFolderForm({ id: null, folderName: '', description: '', thumbnailUrl: '', sortOrder: 0 });
        await refreshAndSyncModalSeries(seriesId);
      }
    } finally {
      setSavingTsItem(false);
    }
  };

  const handleMoveTsFolder = async (seriesId, folders, index, dir) => {
    const targetIdx = index + dir;
    if (targetIdx < 0 || targetIdx >= folders.length) return;
    const reordered = [...folders];
    const tmp = reordered[index];
    reordered[index] = reordered[targetIdx];
    reordered[targetIdx] = tmp;
    const res = await authFetch(`${API_BASE}/premium-catalog/test-series/folders/reorder`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ items: reordered.map((f, i) => ({ id: f.id, sortOrder: i + 1 })) }),
    });
    if (res.ok) await refreshAndSyncModalSeries(seriesId);
  };

  const handleDeleteTsFolder = async (seriesId, folderId) => {
    if (!window.confirm('Delete this folder and its tests?')) return;
    const res = await authFetch(`${API_BASE}/premium-catalog/test-series/folders/${folderId}/delete`, { method: 'POST' });
    if (res.ok) {
      showNotification('Folder deleted.');
      await refreshAndSyncModalSeries(seriesId);
    }
  };

  const handleAddChildTestInFolder = async (series, e) => {
    e.preventDefault();
    if (!tsChildTestForm.title.trim() || !tsChildTestForm.folderId) return;
    setSavingTsItem(true);
    try {
      const url = tsChildTestForm.id
        ? `${API_BASE}/premium-catalog/mock-tests/${tsChildTestForm.id}/update`
        : `${API_BASE}/premium-catalog/mock-tests`;
      const res = await authFetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          title: tsChildTestForm.title.trim(),
          subject: tsChildTestForm.subject.trim() || series.subject,
          classGrade: series.classGrade || 'All',
          categoryName: series.categoryName,
          subCategoryName: series.subCategoryName,
          taxonomyPath: series.taxonomyPath,
          durationMinutes: Number(tsChildTestForm.durationMinutes || 30),
          totalMarks: Number(tsChildTestForm.totalMarks || 50),
          testType: normalizeTestCategory(tsChildTestForm.testType),
          price: 0,
          isFree: series.isFree,
          isFreePreview: Boolean(tsChildTestForm.isFreePreview),
          thumbnailUrl: tsChildTestForm.thumbnailUrl || '',
          testSeriesId: series.id,
          folderId: tsChildTestForm.folderId,
          targetAudience: series.targetAudience || 'student',
        }),
      });
      const data = await res.json().catch(() => ({}));
      const savedId = data?.test?.id || tsChildTestForm.id;
      if (res.ok && savedId) {
        if (tsChildTestForm.pdfFile) {
          showNotification('Test saved! Extracting up to 200 questions from PDF via AI...');
          await handleExtractPdfForTest(savedId, tsChildTestForm.pdfFile, true);
        } else {
          showNotification(tsChildTestForm.id ? 'Mock test updated!' : 'Mock test added to folder!');
        }
        setTsChildTestForm({ id: null, folderId: null, title: '', subject: series.subject || 'General', testType: 'MOCK_TEST', durationMinutes: 30, totalMarks: 50, isFreePreview: false, thumbnailUrl: '', pdfFile: null });
        await refreshAndSyncModalSeries(series.id);
      }
    } finally {
      setSavingTsItem(false);
    }
  };

  const handleDeleteChildTestInFolder = async (seriesId, testId) => {
    if (!window.confirm('Delete this test?')) return;
    const res = await authFetch(`${API_BASE}/premium-catalog/mock-tests/${testId}/delete`, { method: 'POST' });
    if (res.ok) {
      showNotification('Test deleted.');
      await refreshAndSyncModalSeries(seriesId);
    }
  };

  const handleSavePremEdit = async (kind, id, payload) => {
    try {
      const endpoint = kind === 'batch' ? `${API_BASE}/premium-catalog/batches/${id}/update` : `${API_BASE}/premium-catalog/mock-tests/${id}/update`;
      const res = await authFetch(endpoint, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      if (res.ok) {
        showNotification(`Updated ${kind === 'batch' ? 'Batch' : 'Test Series'}!`);
        setActiveModal(null);
        fetchPremiumCatalog();
      }
    } catch (_) {}
  };

  const handleCreatePremBatch = async (e) => {
    e.preventDefault();
    try {
      const payload = {
        ...newPremBatch,
        monthlyFee: newPremBatch.isFree ? 0 : Number(newPremBatch.monthlyFee || 0),
        originalPrice: newPremBatch.originalPrice ? Number(newPremBatch.originalPrice) : null,
        isFree: Boolean(newPremBatch.isFree || Number(newPremBatch.monthlyFee || 0) <= 0),
        isActive: newPremBatch.isActive !== false,
        classGrade: newPremBatch.subCategoryName || newPremBatch.classGrade,
      };
      const res = await authFetch(`${API_BASE}/premium-catalog/batches`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      if (res.ok) {
        showNotification('Premium Batch created!');
        setNewPremBatch({ ...newPremBatch, title: '', thumbnailUrl: '', originalPrice: '' });
        fetchPremiumCatalog();
        fetchTaxonomyTree();
      }
    } catch (_) {}
  };

  const handleCreatePremTest = async (e) => {
    e.preventDefault();
    setCreatingPremTest(true);
    try {
      const payload = {
        ...newPremTest,
        price: newPremTest.isFree ? 0 : Number(newPremTest.price || 0),
        originalPrice: newPremTest.originalPrice ? Number(newPremTest.originalPrice) : null,
        isFree: Boolean(newPremTest.isFree || Number(newPremTest.price || 0) <= 0),
        isActive: newPremTest.isActive !== false,
        classGrade: newPremTest.subCategoryName || newPremTest.classGrade,
      };
      const res = await authFetch(`${API_BASE}/premium-catalog/mock-tests`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      const data = await res.json().catch(() => ({}));
      if (res.ok && data?.test?.id) {
        if (premTestPdfFile) {
          showNotification('Test Series created! Extracting up to 200 questions from PDF via AI...');
          await handleExtractPdfForTest(data.test.id, premTestPdfFile, true);
          setPremTestPdfFile(null);
        } else {
          showNotification('Premium Test Series created!');
          fetchPremiumCatalog();
        }
        setNewPremTest({ ...newPremTest, title: '', thumbnailUrl: '', originalPrice: '' });
        fetchTaxonomyTree();
      } else {
        showNotification(data.message || 'Failed to create test series.');
      }
    } catch (err) {
      showNotification(`Error: ${err.message}`);
    } finally {
      setCreatingPremTest(false);
    }
  };

  const handleExtractPdfForTest = async (testId, file = null, skipNotice = false) => {
    setExtractingTestId(testId);
    try {
      const fd = new FormData();
      if (file) fd.append('file', file);
      const res = await authFetch(`${API_BASE}/premium-catalog/mock-tests/${testId}/extract-questions-from-pdf`, {
        method: 'POST',
        body: fd,
      });
      const data = await res.json().catch(() => ({}));
      if (res.ok) {
        showNotification(data.message || `Extracted ${data.extractedCount || 0} live questions!`);
        fetchPremiumCatalog();
      } else if (!skipNotice || data.message) {
        showNotification(data.message || 'PDF question extraction failed.');
      }
    } catch (err) {
      showNotification(`Extract error: ${err.message}`);
    } finally {
      setExtractingTestId(null);
    }
  };

  const openTeacherHistory = async (teacherId) => {
    setActiveModal('teacherHistory');
    setTeacherHistoryLoading(true);
    setTeacherHistory(null);
    setTeacherHistoryFilter('all');
    try {
      const res = await authFetch(`${API_BASE}/teachers/${teacherId}/full-history`);
      const data = await res.json().catch(() => null);
      if (res.ok && data) {
        setTeacherHistory(data);
      } else {
        showNotification(data?.message || 'Could not load teacher full history.');
      }
    } catch (err) {
      showNotification(`History error: ${err.message}`);
    } finally {
      setTeacherHistoryLoading(false);
    }
  };

  const fetchNotificationsAdmin = async () => {
    try {
      const [tplRes, sentRes] = await Promise.all([
        authFetch(`${API_BASE}/notifications/templates`),
        authFetch(`${API_BASE}/notifications/sent`),
      ]);
      if (tplRes.ok) {
        const d = await tplRes.json();
        if (Array.isArray(d)) setNotifTemplates(d);
      }
      if (sentRes.ok) {
        const s = await sentRes.json();
        if (Array.isArray(s)) setNotifSentHistory(s);
      }
    } catch (_) {}
  };

  const handleSaveTemplate = async (tpl) => {
    try {
      const res = await authFetch(`${API_BASE}/notifications/templates/${tpl.id}/update`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          title: tpl.title,
          bodyTemplate: tpl.bodyTemplate,
          isActive: tpl.isActive,
        }),
      });
      const data = await res.json().catch(() => ({}));
      if (res.ok) {
        showNotification('Auto-message template saved!');
        fetchNotificationsAdmin();
      } else {
        showNotification(data.message || 'Failed to save template.');
      }
    } catch (err) {
      showNotification(`Save error: ${err.message}`);
    }
  };

  const handleSendNotification = async (e) => {
    e.preventDefault();
    setSendingNotif(true);
    try {
      const res = await authFetch(`${API_BASE}/notifications/send`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          targetRole: notifForm.targetRole,
          userId: notifForm.targetRole === 'user' && notifForm.userId ? Number(notifForm.userId) : null,
          title: notifForm.title,
          message: notifForm.message,
          type: notifForm.type,
        }),
      });
      const data = await res.json().catch(() => ({}));
      if (res.ok) {
        showNotification('Notification broadcast sent!');
        setNotifForm({ ...notifForm, title: '', message: '' });
        fetchNotificationsAdmin();
      } else {
        showNotification(data.message || 'Failed to send notification.');
      }
    } catch (err) {
      showNotification(`Send error: ${err.message}`);
    } finally {
      setSendingNotif(false);
    }
  };

  const handlePromoteContent = async (itemType, id, decision, targetAudience, commissionPercent) => {
    try {
      const res = await authFetch(`${API_BASE}/premium-catalog/promote/${itemType}/${id}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ decision, targetAudience, commissionPercent: commissionPercent ? Number(commissionPercent) : null }),
      });
      if (res.ok) {
        showNotification(`Content ${decision}d!`);
        setActiveModal(null);
        fetchPremiumCatalog();
      }
    } catch (_) {}
  };

  const handleMarkPayoutPaid = async (payoutId, utr) => {
    try {
      const res = await authFetch(`${API_BASE}/payouts/${payoutId}/mark-paid`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ settlementReference: utr }),
      });
      if (res.ok) {
        showNotification(`Payout #${payoutId} marked Paid!`);
        setActiveModal(null);
        fetchPayoutsQueue();
      }
    } catch (_) {}
  };

  const parsePlansPayload = (raw) => {
    if (Array.isArray(raw)) return raw;
    if (raw && Array.isArray(raw.plans)) return raw.plans;
    if (raw && Array.isArray(raw.data)) return raw.data;
    return [];
  };

  const fetchAiStudio = async () => {
    try {
      const [ovRes, plansRes] = await Promise.all([
        authFetch(`${API_BASE}/ai-studio/overview`),
        authFetch(`${API_BASE}/ai-studio/plans`).catch(() => null),
      ]);
      if (!ovRes.ok) {
        const err = await ovRes.json().catch(() => ({}));
        showNotification(err.message || `Failed to load AI Studio overview (HTTP ${ovRes.status}).`);
        return;
      }
      const data = await ovRes.json();
      let plansList = parsePlansPayload(data.plans);
      if (plansRes && plansRes.ok) {
        const pJson = await plansRes.json().catch(() => null);
        const parsed = parsePlansPayload(pJson);
        if (parsed.length > 0 || Array.isArray(pJson)) plansList = parsed;
      } else {
        const pubRes = await fetch(`${ROOT_API}/ai-studio/plans`).catch(() => null);
        if (pubRes && pubRes.ok) {
          const pJson = await pubRes.json().catch(() => null);
          plansList = parsePlansPayload(pJson);
        } else if (plansRes && !plansRes.ok) {
          const err = await plansRes.json().catch(() => ({}));
          showNotification(err.message || `Failed to load AI Studio plans (HTTP ${plansRes.status}).`);
        }
      }
      setAiStudioData({
        kpis: data.kpis || { activeTeachers: 0, totalGenerations: 0, pendingRequests: 0, expiringSoon: 0 },
        teachers: data.teachers || [],
        requests: data.requests || [],
        logs: data.logs || [],
        plans: plansList,
      });
    } catch (err) {
      showNotification(`Error loading AI Studio: ${err.message}`);
    }
  };

  const handleToggleAiTeacher = async (t) => {
    try {
      const res = await authFetch(`${API_BASE}/ai-studio/teachers/${t.teacherUserId}/subscription`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          isEnabled: !t.isEnabled,
          planName: t.planName && t.planName !== 'None' ? t.planName : 'Starter',
          totalQuota: t.totalQuota > 0 ? t.totalQuota : 25,
          resetUsedQuota: false,
          maxItemsPerJob: t.maxItemsPerJob || 30,
          expiresAt: t.expiresAt || null,
          canExportPdf: t.canExportPdf !== false,
          canExportImages: t.canExportImages !== false,
          canPublishApp: t.canPublishApp !== false,
        }),
      });
      if (res.ok) {
        showNotification(`AI Studio ${!t.isEnabled ? 'enabled' : 'disabled'} for ${t.fullName}.`);
        fetchAiStudio();
      }
    } catch (_) {}
  };

  const handleSaveAiSubscription = async (teacherId, payload) => {
    try {
      const res = await authFetch(`${API_BASE}/ai-studio/teachers/${teacherId}/subscription`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      if (res.ok) {
        showNotification('AI Studio subscription saved!');
        setActiveModal(null);
        fetchAiStudio();
      } else {
        const d = await res.json().catch(() => ({}));
        showNotification(d.message || `Failed to save subscription (HTTP ${res.status}).`);
      }
    } catch (err) {
      showNotification(`Error saving subscription: ${err.message}`);
    }
  };

  const handleResolveAiRequest = async (id, decision, approvedQuota, validDays, planName, adminNote) => {
    try {
      const res = await authFetch(`${API_BASE}/ai-studio/requests/${id}/resolve`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ decision, approvedQuota, validDays, planName, adminNote }),
      });
      if (res.ok) {
        showNotification(`AI Request #${id} ${decision}.`);
        setActiveModal(null);
        fetchAiStudio();
      } else {
        const errData = await res.json().catch(() => ({}));
        showNotification(errData.message || `Failed to ${decision} request #${id}`);
      }
    } catch (err) {
      showNotification(`Error updating AI request: ${err.message}`);
    }
  };

  const handleSaveAiPlan = async (planId, payload) => {
    try {
      const url = planId
        ? `${API_BASE}/ai-studio/plans/${planId}/update`
        : `${API_BASE}/ai-studio/plans`;
      const res = await authFetch(url, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      if (res.ok) {
        showNotification(planId ? 'AI Studio plan updated.' : 'AI Studio plan created.');
        setActiveModal(null);
        fetchAiStudio();
      } else {
        const d = await res.json().catch(() => ({}));
        showNotification(d.message || `Could not save AI plan (HTTP ${res.status}).`);
      }
    } catch (err) {
      showNotification(`Error saving AI plan: ${err.message}`);
    }
  };

  const handleDeleteAiPlan = async (planId, name) => {
    if (!window.confirm(`Delete AI Studio plan "${name}"?`)) return;
    try {
      const res = await authFetch(`${API_BASE}/ai-studio/plans/${planId}/delete`, { method: 'POST' });
      if (res.ok) {
        showNotification(`Deleted plan "${name}".`);
        fetchAiStudio();
      } else {
        const d = await res.json().catch(() => ({}));
        showNotification(d.message || `Failed to delete plan "${name}" (HTTP ${res.status}).`);
      }
    } catch (err) {
      showNotification(`Error deleting plan: ${err.message}`);
    }
  };

  const handleToggleAiPlanActive = async (p) => {
    try {
      const res = await authFetch(`${API_BASE}/ai-studio/plans/${p.id}/update`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          name: p.name,
          priceInr: p.priceInr,
          credits: p.credits,
          validityDays: p.validityDays,
          isFreeTrial: !!p.isFreeTrial,
          isActive: !p.isActive,
          sortOrder: p.sortOrder || 0,
        }),
      });
      if (res.ok) {
        showNotification(`Plan "${p.name}" marked ${!p.isActive ? 'Active' : 'Inactive'}.`);
        fetchAiStudio();
      } else {
        const d = await res.json().catch(() => ({}));
        showNotification(d.message || `Failed to update plan status (HTTP ${res.status}).`);
      }
    } catch (err) {
      showNotification(`Error toggling plan: ${err.message}`);
    }
  };

  const handleAssignAiPlan = async (teacherId, planId, resetUsedQuota, replaceQuota) => {
    if (!planId) {
      showNotification('Please select an AI Studio plan.');
      return;
    }
    try {
      const res = await authFetch(`${API_BASE}/ai-studio/teachers/${teacherId}/assign-plan`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ planId: Number(planId), resetUsedQuota, replaceQuota }),
      });
      if (res.ok) {
        const d = await res.json().catch(() => ({}));
        showNotification(d.message || 'Plan assigned to teacher.');
        setActiveModal(null);
        fetchAiStudio();
      } else {
        const d = await res.json().catch(() => ({}));
        showNotification(d.message || `Failed to assign plan (HTTP ${res.status}).`);
      }
    } catch (err) {
      showNotification(`Error assigning plan: ${err.message}`);
    }
  };

  const fetchAdminPaySettings = async () => {
    try {
      const res = await fetch(`${ROOT_API}/payments/admin-info`);
      if (res.ok) {
        const data = await res.json();
        setAdminPaySettings({
          paymentQrUrl: data.paymentQrUrl || '',
          paymentUpiId: data.paymentUpiId || '',
          paymentPhone: data.paymentPhone || '',
          paymentApprovalMessage: data.paymentApprovalMessage || 'Payment karne ke baad apna screenshot aur UPI details submit karein. Verification ke baad kuchh hi samay mein aapka access approve ho jayega.',
        });
      }
    } catch (_) {}
  };

  const fetchPaymentProofs = async () => {
    try {
      const res = await authFetch(`${API_BASE}/payment-proofs`);
      if (!res.ok) return;
      const data = await res.json();
      if (Array.isArray(data)) setPaymentProofs(data);
    } catch (_) {}
  };

  const handleUploadAdminQr = async (e) => {
    const file = e.target.files?.[0];
    if (!file) return;
    setUploadingAdminQr(true);
    try {
      const fd = new FormData();
      fd.append('file', file);
      fd.append('category', 'documents');
      const res = await authFetch(`${ROOT_API}/upload?categoryQuery=documents`, { method: 'POST', body: fd });
      const data = await res.json();
      if (res.ok && data.url) {
        setAdminPaySettings((prev) => ({ ...prev, paymentQrUrl: data.url }));
        showNotification('Admin QR image uploaded! Click "Save Admin UPI Settings" to apply.');
      } else {
        showNotification(data.message || 'QR upload failed.');
      }
    } catch (_) {
      showNotification('Failed to upload QR image.');
    } finally {
      setUploadingAdminQr(false);
    }
  };

  const handleSaveAdminPaySettings = async (e) => {
    e.preventDefault();
    try {
      const res = await authFetch(`${API_BASE}/payment-settings`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(adminPaySettings),
      });
      const data = await res.json();
      if (res.ok) {
        showNotification(data.message || 'Admin UPI / QR settings saved!');
      } else {
        showNotification(data.message || 'Failed to save payment settings.');
      }
    } catch (_) {
      showNotification('Unable to save payment settings.');
    }
  };

  const handleReviewPaymentProof = async (id, decision) => {
    try {
      const res = await authFetch(`${API_BASE}/payment-proofs/${id}/review`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ decision, reviewNote: `${decision} by Admin` }),
      });
      const data = await res.json();
      if (!res.ok) {
        showNotification(data.message || 'Failed to review proof.');
        return;
      }
      setPaymentProofs((prev) => prev.map((p) => (p.id === id ? { ...p, status: decision } : p)));
      showNotification(data.message || `Payment proof #${id} ${decision}!`);
    } catch (_) {
      showNotification('Unable to review payment proof.');
    }
  };

  const handleApiFailure = async (res, label) => {
    let msg = `${label} failed (HTTP ${res.status}).`;
    try {
      const err = await res.json();
      if (err?.message) msg = `${label}: ${err.message}`;
    } catch (_) {}
    showNotification(msg);
  };

  const fetchUsers = async () => {
    try {
      const res = await authFetch(`${API_BASE}/users`);
      if (!res.ok) {
        await handleApiFailure(res, 'Users fetch');
        return;
      }
      const data = await res.json();
      const list = Array.isArray(data) ? data : (data?.users || []);
      setUsers(list.map((u) => ({
        id: u.id,
        fullName: u.fullName || '',
        mobileNumber: u.mobileNumber || '',
        email: u.email || '',
        role: u.role || 'Student',
        state: u.state || '',
        city: u.city || '',
        locality: u.locality || '',
        isSuspended: !!u.isSuspended,
        subscriptionTier: u.subscriptionTier || 'Free',
        verificationStatus: u.verificationStatus || null,
        verificationBadges: u.verificationBadges || null,
        resumeUrl: u.resumeUrl || '',
        createdAt: u.createdAt || '',
      })));
    } catch (_) {
      showNotification('Unable to load Users from server.');
    }
  };

  const fetchDocuments = async () => {
    try {
      const res = await authFetch(`${API_BASE}/documents/pending`);
      if (!res.ok) {
        await handleApiFailure(res, 'Pending documents fetch');
        return;
      }
      const data = await res.json();
      const list = Array.isArray(data) ? data : (data?.docs || []);
      setDocs(list.map((d) => ({
        id: d.id,
        teacherId: d.teacherId,
        teacherName: d.teacherName || 'Teacher',
        city: d.city || '',
        docType: d.docType || d.documentType || '',
        docUrl: d.docUrl || d.fileUrl || '',
        status: d.status || 'Pending',
        uploadedAt: d.uploadedAt || '',
      })));
    } catch (_) {
      showNotification('Unable to load Pending Documents.');
    }
  };

  const fetchUnmatched = async () => {
    try {
      const res = await authFetch(`${API_BASE}/unmatched-requirements`);
      if (!res.ok) return;
      const data = await res.json();
      setUnmatched(Array.isArray(data?.unmatched) ? data.unmatched : []);
    } catch (_) {}
  };

  const fetchPayouts = async () => {
    try {
      const res = await authFetch(`${API_BASE}/payouts/pending`);
      if (!res.ok) return;
      const data = await res.json();
      if (Array.isArray(data)) setPayouts(data);
    } catch (_) {}
  };

  const fetchComplaints = async () => {
    try {
      const res = await authFetch(`${API_BASE}/complaints`);
      if (!res.ok) return;
      const data = await res.json();
      if (Array.isArray(data)) setComplaints(data);
    } catch (_) {}
  };

  const fetchPromos = async () => {
    try {
      const res = await authFetch(`${API_BASE}/promos`);
      if (!res.ok) return;
      const data = await res.json();
      if (Array.isArray(data)) setPromos(data);
    } catch (_) {}
  };

  const fetchBatches = async () => {
    try {
      const res = await authFetch(`${API_BASE}/batches`);
      if (!res.ok) return;
      const data = await res.json();
      if (Array.isArray(data)) setBatches(data);
    } catch (_) {}
  };

  const fetchAuditLogs = async () => {
    try {
      const res = await authFetch(`${API_BASE}/audit-logs`);
      if (!res.ok) return;
      const data = await res.json();
      if (Array.isArray(data)) setAuditLogs(data);
    } catch (_) {}
  };

  const fetchContentModeration = async () => {
    try {
      const res = await authFetch(`${API_BASE}/content-moderation`);
      if (res.ok) {
        const data = await res.json();
        setModeration(data);
      }
    } catch (_) {}
  };

  const handleToggleContent = async (itemType, id) => {
    try {
      await authFetch(`${API_BASE}/content/${itemType}/${id}/toggle`, { method: 'POST' });
    } catch (_) {}
    if (itemType === 'Comment') {
      setModeration((prev) => ({ ...prev, comments: prev.comments.filter((c) => c.id !== id) }));
      showNotification(`Spam comment #${id} deleted.`);
    } else if (itemType === 'Batch') {
      setModeration((prev) => ({ ...prev, batches: prev.batches.map((b) => (b.id === id ? { ...b, isActive: !b.isActive } : b)) }));
      showNotification(`Batch #${id} visibility updated.`);
    } else if (itemType === 'StudyMaterial') {
      setModeration((prev) => ({ ...prev, studyMaterials: prev.studyMaterials.map((m) => (m.id === id ? { ...m, isActive: !m.isActive } : m)) }));
      showNotification(`Study Material #${id} visibility updated.`);
    } else if (itemType === 'MockTest') {
      setModeration((prev) => ({ ...prev, mockTests: prev.mockTests.map((t) => (t.id === id ? { ...t, isActive: !t.isActive } : t)) }));
      showNotification(`Mock Test #${id} visibility updated.`);
    }
  };

  const handleDeleteCategory = async (id) => {
    try {
      await authFetch(`${API_BASE}/categories/${id}`, { method: 'DELETE' });
    } catch (_) {}
    setCatalogCats((prev) => prev.filter((c) => c.id !== id));
    showNotification(`Category #${id} removed.`);
  };

  const handleDeletePlan = async (id) => {
    try {
      await authFetch(`${API_BASE}/premium-plans/${id}`, { method: 'DELETE' });
    } catch (_) {}
    setPremiumPlans((prev) => prev.filter((p) => p.id !== id));
    showNotification(`Plan #${id} deleted.`);
  };

  const handleVerifyBadges = async (teacherId, badges) => {
    try {
      await authFetch(`${API_BASE}/teachers/${teacherId}/verify-badges`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(badges),
      });
    } catch (_) {}
    setUsers((prev) => prev.map((u) => (u.id === teacherId ? { ...u, verificationBadges: badges } : u)));
    showNotification(`4-Level Trust Badges updated for Teacher #${teacherId}!`);
    setActiveModal(null);
  };

  const fetchCatalogAndPlans = async () => {
    try {
      const [cRes, pRes] = await Promise.all([
        authFetch(`${API_BASE}/catalog-categories`),
        authFetch(`${API_BASE}/premium-plans`),
      ]);
      if (cRes.ok) {
        const cData = await cRes.json();
        if (Array.isArray(cData) && cData.length > 0) setCatalogCats(cData);
      }
      if (pRes.ok) {
        const pData = await pRes.json();
        if (Array.isArray(pData) && pData.length > 0) setPremiumPlans(pData);
      }
    } catch (_) {}
  };

  const handleAddCategory = async (e) => {
    e.preventDefault();
    if (!newCat.subName.trim()) return;
    let created = { id: Date.now(), ...newCat, isActive: true };
    try {
      const res = await authFetch(`${API_BASE}/catalog-categories`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ ...newCat, sortOrder: catalogCats.length + 1, isActive: true }),
      });
      if (res.ok) created = await res.json();
    } catch (_) {}
    setCatalogCats((prev) => [...prev, created]);
    setNewCat({ parentName: 'One-Day Exams', subName: '', subjectsCsv: '' });
    showNotification(`Category "${created.subName}" added!`);
  };

  const handleToggleCategory = async (cat) => {
    const updated = { ...cat, isActive: !cat.isActive };
    try {
      await authFetch(`${API_BASE}/catalog-categories/${cat.id}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(updated),
      });
    } catch (_) {}
    setCatalogCats((prev) => prev.map((c) => (c.id === cat.id ? updated : c)));
  };

  const handleAddPremiumPlan = async (e) => {
    e.preventDefault();
    if (!newPlan.planName.trim()) return;
    let created = { id: Date.now(), ...newPlan, isActive: true };
    try {
      const res = await authFetch(`${API_BASE}/premium-plans`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ ...newPlan, durationMonths: Number(newPlan.durationMonths), price: Number(newPlan.price), isActive: true }),
      });
      if (res.ok) created = await res.json();
    } catch (_) {}
    setPremiumPlans((prev) => [...prev, created]);
    setNewPlan({ planName: '', durationMonths: 1, price: 199, allowsUnlimitedTeacherChat: true, featuresSummary: '' });
    showNotification(`Premium Plan "${created.planName}" saved!`);
  };

  const fetchOverview = async () => {
    try {
      const res = await authFetch(`${API_BASE}/overview`);
      if (!res.ok) {
        await handleApiFailure(res, 'Overview fetch');
        return;
      }
      const data = await res.json();
      setOverview((prev) => ({ ...prev, ...data }));
    } catch (_) {
      showNotification('Unable to load Overview from server.');
    }
  };

  const fetchSettings = async () => {
    try {
      const res = await authFetch(`${API_BASE}/settings`);
      if (res.ok) {
        const data = await res.json();
        if (data && Object.keys(data).length > 0) {
          setPlatformSettings((prev) => ({ ...prev, ...data }));
        }
      }
    } catch (_) {}
  };

  const handleSaveSettings = async (e) => {
    e.preventDefault();
    try {
      await authFetch(`${API_BASE}/settings`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ settings: platformSettings }),
      });
    } catch (_) {}
    setAuditLogs((prev) => [
      {
        id: Date.now(),
        adminUser: adminRole,
        actionType: 'PLATFORM_SETTINGS_UPDATED',
        entityName: 'PlatformSettings',
        entityId: 0,
        changeDetails: `Commission ${platformSettings.default_commission_pct}% • Replacement ${platformSettings.replacement_guarantee_days} days`,
        ipAddress: '127.0.0.1',
        createdAt: new Date().toISOString().replace('T', ' ').substring(0, 19),
      },
      ...prev,
    ]);
    showNotification('Platform configuration saved!');
  };

  const handleRoleChange = (nextRole) => {
    setAdminRole(nextRole);
    const allowed = ROLE_TABS[nextRole] || ['overview'];
    if (!allowed.includes(tab)) {
      setTab(allowed[0]);
    }
    showNotification(`Switched Admin Role to ${nextRole}`);
  };

  const handleDocReview = async (docId, decision, reason = 'Verified according to TutorSetu Trust Guidelines') => {
    try {
      await authFetch(`${API_BASE}/documents-queue/${docId}/review`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ decision, reason }),
      });
    } catch (_) {}
    setDocs((prev) => prev.map((d) => (d.id === docId ? { ...d, status: decision } : d)));
    setAuditLogs((prev) => [
      {
        id: Date.now(),
        adminUser: 'SuperAdmin',
        actionType: `DOCUMENT_${decision.toUpperCase()}`,
        entityName: 'TeacherDocuments',
        entityId: docId,
        changeDetails: `${decision} document with reason: ${reason}`,
        ipAddress: '127.0.0.1',
        createdAt: new Date().toISOString().replace('T', ' ').substring(0, 19),
      },
      ...prev,
    ]);
    showNotification(`Document #${docId} marked as ${decision}!`);
    setActiveModal(null);
  };

  const handleSettlePayout = async (payoutId, txRef, notes) => {
    try {
      await authFetch(`${API_BASE}/payouts/${payoutId}/settle`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ transactionRef: txRef, notes }),
      });
    } catch (_) {}
    setPayouts((prev) => prev.map((p) => (p.id === payoutId ? { ...p, status: 'Settled' } : p)));
    setAuditLogs((prev) => [
      {
        id: Date.now(),
        adminUser: 'SuperAdmin',
        actionType: 'PAYOUT_SETTLED',
        entityName: 'TeacherPayouts',
        entityId: payoutId,
        changeDetails: `Settled with Ref: ${txRef} • ${notes}`,
        ipAddress: '127.0.0.1',
        createdAt: new Date().toISOString().replace('T', ' ').substring(0, 19),
      },
      ...prev,
    ]);
    showNotification(`Payout #${payoutId} settled successfully!`);
    setActiveModal(null);
  };

  const handleToggleUserStatus = async (userId, currentSuspended, reason) => {
    const newStatus = !currentSuspended;
    try {
      await authFetch(`${API_BASE}/users/${userId}/status`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ isSuspended: newStatus, reason }),
      });
    } catch (_) {}
    setUsers((prev) => prev.map((u) => (u.id === userId ? { ...u, isSuspended: newStatus } : u)));
    setAuditLogs((prev) => [
      {
        id: Date.now(),
        adminUser: 'SuperAdmin',
        actionType: newStatus ? 'USER_SUSPENDED' : 'USER_REACTIVATED',
        entityName: 'Users',
        entityId: userId,
        changeDetails: `${newStatus ? 'Suspended' : 'Reactivated'} user. Reason: ${reason}`,
        ipAddress: '127.0.0.1',
        createdAt: new Date().toISOString().replace('T', ' ').substring(0, 19),
      },
      ...prev,
    ]);
    showNotification(`User #${userId} is now ${newStatus ? 'Suspended' : 'Active'}!`);
    setActiveModal(null);
  };

  const handleAssignTutor = async (reqId, teacherId) => {
    try {
      await authFetch(`${API_BASE}/unmatched-requirements/${reqId}/assign?teacherId=${teacherId}`, { method: 'POST' });
    } catch (_) {}
    setUnmatched((prev) => prev.filter((r) => r.id !== reqId));
    showNotification(`Tutor #${teacherId} successfully matched to Requirement #${reqId}!`);
    setActiveModal(null);
  };

  const handleAddPromo = async (promoData) => {
    try {
      await authFetch(`${API_BASE}/promo-codes`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(promoData),
      });
    } catch (_) {}
    setPromos((prev) => [...prev, { ...promoData, id: Date.now(), isActive: true }]);
    showNotification(`Promo Code ${promoData.code} created successfully!`);
    setActiveModal(null);
  };

  const handleResolveComplaint = async (complaintId, decision, notes) => {
    try {
      await authFetch(`${API_BASE}/complaints/${complaintId}/resolve`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ decision, resolutionNotes: notes }),
      });
    } catch (_) {}
    setComplaints((prev) => prev.map((c) => (c.id === complaintId ? { ...c, status: decision } : c)));
    showNotification(`Complaint #${complaintId} marked as ${decision}!`);
    setActiveModal(null);
  };

  const filteredUsers = users.filter((u) => {
    const q = userSearch.toLowerCase();
    const matchesSearch =
      (u.fullName || '').toLowerCase().includes(q) ||
      (u.email || '').toLowerCase().includes(q) ||
      (u.mobileNumber || '').includes(userSearch) ||
      (u.city || '').toLowerCase().includes(q);
    const matchesRole = !userRoleFilter || (u.role || '').toLowerCase() === userRoleFilter.toLowerCase();
    return matchesSearch && matchesRole;
  });

  const selectTab = (nextTab) => {
    setTab(nextTab);
    setMobileMenuOpen(false);
    if (nextTab === 'users') fetchUsers();
    if (nextTab === 'docs') fetchDocuments();
    if (nextTab === 'batches') fetchBatches();
    if (nextTab === 'premiumCatalog') {
      fetchPremiumCatalog();
      fetchTaxonomyTree();
    }
    if (nextTab === 'notifications') fetchNotificationsAdmin();
    if (nextTab === 'payouts') {
      fetchAdminPaySettings();
      fetchPaymentProofs();
    }
  };

  if (!isValidAdminSession(adminToken, adminUser)) {
    return (
      <div className="login-shell">
        <div className="login-card">
          <div className="login-brand">
            <img src="./logo.jpeg" alt="TutorSetu Logo" onError={(e) => { e.target.src = '/logo.jpeg'; }} />
            <div>
              <h2 style={{ color: '#0a1f5c', fontSize: '20px', fontWeight: 800 }}>TutorSetu India</h2>
              <span style={{ color: '#ff6b00', fontSize: '11.5px', fontWeight: 700 }}>ADMIN OPERATIONS CONSOLE</span>
            </div>
          </div>

          {authError && <div className="badge badge-red" style={{ display: 'block', marginBottom: '12px', padding: '8px 12px', fontSize: '12.5px' }}>{authError}</div>}
          {authMsg && <div className="badge badge-green" style={{ display: 'block', marginBottom: '12px', padding: '8px 12px', fontSize: '12.5px' }}>{authMsg}</div>}

          {authMode === 'login' ? (
            <form onSubmit={handleAdminLogin} style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
              <h3 style={{ color: '#0a1f5c', fontSize: '17px' }}>Admin Sign In</h3>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Admin Email</label>
                <input type="email" required className="input-control" style={{ width: '100%' }} value={loginEmail} onChange={(e) => setLoginEmail(e.target.value)} />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Password</label>
                <input type="password" required className="input-control" style={{ width: '100%' }} placeholder="Enter Admin Password" value={loginPassword} onChange={(e) => setLoginPassword(e.target.value)} />
              </div>
              <button type="submit" className="btn btn-orange" style={{ padding: '11px', fontSize: '14px' }} disabled={authLoading}>
                {authLoading ? 'Signing In...' : 'Sign In to Admin Console'}
              </button>
              <button type="button" className="btn btn-outline" onClick={() => { setAuthMode('forgot'); setAuthError(''); setAuthMsg(''); }}>
                Forgot Password (via Email OTP)?
              </button>
            </form>
          ) : (
            <form onSubmit={handleForgotReset} style={{ display: 'flex', flexDirection: 'column', gap: '12px' }}>
              <h3 style={{ color: '#0a1f5c', fontSize: '17px' }}>Reset Password via Brevo OTP</h3>
              <div>
                <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Registered Admin Email</label>
                <input type="email" required className="input-control" style={{ width: '100%' }} value={loginEmail} onChange={(e) => setLoginEmail(e.target.value)} />
              </div>
              {!forgotOtpSent ? (
                <button type="button" className="btn btn-orange" style={{ padding: '11px' }} onClick={handleForgotSendOtp} disabled={authLoading}>
                  {authLoading ? 'Sending OTP...' : 'Send Brevo Email OTP'}
                </button>
              ) : (
                <>
                  <input type="text" required className="input-control" placeholder="Enter 6-digit Email OTP" value={forgotOtp} onChange={(e) => setForgotOtp(e.target.value)} />
                  <input type="password" required minLength={6} className="input-control" placeholder="New Password (6+ chars)" value={forgotNewPass} onChange={(e) => setForgotNewPass(e.target.value)} />
                  <button type="submit" className="btn btn-approve" style={{ padding: '11px' }} disabled={authLoading}>
                    {authLoading ? 'Verifying...' : 'Verify OTP & Set Password'}
                  </button>
                </>
              )}
              <button type="button" className="btn btn-outline" onClick={() => { setAuthMode('login'); setForgotOtpSent(false); setAuthError(''); }}>
                ← Back to Sign In
              </button>
            </form>
          )}
        </div>
      </div>
    );
  }

  return (
    <div className="layout">
      <div className={`sidebar-backdrop ${mobileMenuOpen ? 'open' : ''}`} onClick={() => setMobileMenuOpen(false)} />
      {/* Sidebar Navigation */}
      <aside className={`sidebar ${mobileMenuOpen ? 'open' : ''}`}>
        <div className="brand">
          <img src="./logo.jpeg" alt="TutorSetu Logo" onError={(e) => { e.target.src = '/logo.jpeg'; }} />
          <div>
            <h2>TutorSetu India</h2>
            <span>{adminRole.toUpperCase()} CONSOLE</span>
          </div>
        </div>
        {ROLE_TABS[adminRole].includes('overview') && (
          <button className={`nav-btn ${tab === 'overview' ? 'active' : ''}`} onClick={() => selectTab('overview')}>📊 Overview & Analytics</button>
        )}
        {ROLE_TABS[adminRole].includes('aiStudio') && (
          <button className={`nav-btn ${tab === 'aiStudio' ? 'active' : ''}`} onClick={() => selectTab('aiStudio')}>✨ AI Studio Control</button>
        )}
        {ROLE_TABS[adminRole].includes('premiumCatalog') && (
          <button className={`nav-btn ${tab === 'premiumCatalog' ? 'active' : ''}`} onClick={() => selectTab('premiumCatalog')}>👑 Premium Catalog</button>
        )}
        {ROLE_TABS[adminRole].includes('categories') && (
          <button className={`nav-btn ${tab === 'categories' ? 'active' : ''}`} onClick={() => selectTab('categories')}>📚 Categories & Exams</button>
        )}
        {ROLE_TABS[adminRole].includes('plans') && (
          <button className={`nav-btn ${tab === 'plans' ? 'active' : ''}`} onClick={() => selectTab('plans')}>💎 Premium Plans</button>
        )}
        {ROLE_TABS[adminRole].includes('moderation') && (
          <button className={`nav-btn ${tab === 'moderation' ? 'active' : ''}`} onClick={() => selectTab('moderation')}>🧹 Content Moderation</button>
        )}
        {ROLE_TABS[adminRole].includes('unmatched') && (
          <button className={`nav-btn ${tab === 'unmatched' ? 'active' : ''}`} onClick={() => selectTab('unmatched')}>🎯 Unmatched Demand</button>
        )}
        {ROLE_TABS[adminRole].includes('docs') && (
          <button className={`nav-btn ${tab === 'docs' ? 'active' : ''}`} onClick={() => selectTab('docs')}>📋 Document Verification ({docs.filter(d => d.status === 'Pending').length})</button>
        )}
        {ROLE_TABS[adminRole].includes('users') && (
          <button className={`nav-btn ${tab === 'users' ? 'active' : ''}`} onClick={() => selectTab('users')}>👥 Users Management</button>
        )}
        {ROLE_TABS[adminRole].includes('payouts') && (
          <button className={`nav-btn ${tab === 'payouts' ? 'active' : ''}`} onClick={() => selectTab('payouts')}>💳 Payments & Teacher Payouts</button>
        )}
        {ROLE_TABS[adminRole].includes('complaints') && (
          <button className={`nav-btn ${tab === 'complaints' ? 'active' : ''}`} onClick={() => selectTab('complaints')}>🛡️ 14-Day Guarantees</button>
        )}
        {ROLE_TABS[adminRole].includes('promos') && (
          <button className={`nav-btn ${tab === 'promos' ? 'active' : ''}`} onClick={() => selectTab('promos')}>🎟️ Promo Codes</button>
        )}
        {ROLE_TABS[adminRole].includes('batches') && (
          <button className={`nav-btn ${tab === 'batches' ? 'active' : ''}`} onClick={() => selectTab('batches')}>📺 Batches & YouTube Live</button>
        )}
        {ROLE_TABS[adminRole].includes('notifications') && (
          <button className={`nav-btn ${tab === 'notifications' ? 'active' : ''}`} onClick={() => selectTab('notifications')}>🔔 Notifications & Messages</button>
        )}
        {ROLE_TABS[adminRole].includes('audit') && (
          <button className={`nav-btn ${tab === 'audit' ? 'active' : ''}`} onClick={() => selectTab('audit')}>🔒 Audit Logs</button>
        )}
        {ROLE_TABS[adminRole].includes('settings') && (
          <button className={`nav-btn ${tab === 'settings' ? 'active' : ''}`} onClick={() => selectTab('settings')}>⚙️ Platform Settings</button>
        )}
        <button className="nav-btn" style={{ marginTop: 'auto', color: '#fca5a5' }} onClick={handleAdminLogout}>🚪 Logout</button>
      </aside>

      {/* Main Content Area */}
      <main className="main">
        <div className="topbar">
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
            <button type="button" className="mobile-menu-btn" onClick={() => setMobileMenuOpen(true)}>☰ Menu</button>
            <h1>Admin Operations Console</h1>
          </div>
          <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
            {alertMsg && <span className="badge badge-green" style={{ padding: '6px 14px', fontSize: '13px' }}>{alertMsg}</span>}
            <select
              value={adminRole}
              onChange={(e) => handleRoleChange(e.target.value)}
              className="role-pill"
              title="Role-Based Admin Permission Guard"
            >
              <option value="SuperAdmin">Role: SuperAdmin</option>
              <option value="DocReviewer">Role: DocReviewer</option>
              <option value="FinanceAdmin">Role: FinanceAdmin</option>
            </select>
            <button type="button" className="btn btn-outline" onClick={handleAdminLogout}>Logout</button>
          </div>
        </div>

        {/* Tab 1: Overview & Revenue */}
        {tab === 'overview' && (
          <>
            <div className="kpi-grid">
              <div className="kpi-card"><div className="kpi-label">Total Registered Students</div><div className="kpi-val">{(overview.totalStudents ?? 0).toLocaleString()}</div></div>
              <div className="kpi-card green"><div className="kpi-label">4-Level Verified Teachers</div><div className="kpi-val">{overview.verifiedTeachers ?? 0}</div></div>
              <div className="kpi-card orange"><div className="kpi-label">Active Tuitions in Progress</div><div className="kpi-val">{overview.activeConnections ?? 0}</div></div>
              <div className="kpi-card orange"><div className="kpi-label">Monthly Platform Commission</div><div className="kpi-val">₹{(overview.platformCommission ?? overview.platformCommissionMonthly ?? 0).toLocaleString()}</div></div>
            </div>

            {/* Visual Analytics Charts */}
            <div className="charts-grid">
              {/* Chart 1: City-wise Demand vs Supply */}
              <div className="panel">
                <div className="panel-header">
                  <h3>City-wise Demand vs Supply</h3>
                  <span className="badge badge-blue">Students vs Tutors</span>
                </div>
                {(overview.cityAnalytics || []).length === 0 ? (
                  <p style={{ fontSize: '12.5px', color: '#5a657d', padding: '12px 0' }}>No city demand/supply data yet.</p>
                ) : (overview.cityAnalytics || []).map((c, idx) => (
                  <div key={idx} className="chart-bar-row">
                    <div className="chart-bar-label">{c.city}</div>
                    <div className="chart-bar-track">
                      <div className="chart-bar-fill" style={{ width: `${Math.min(100, (c.studentDemand || 0) * 3.5)}%`, background: '#0a1f5c' }} title={`Demand: ${c.studentDemand}`} />
                    </div>
                    <div className="chart-bar-track">
                      <div className="chart-bar-fill" style={{ width: `${Math.min(100, (c.teacherSupply || 0) * 3.5)}%`, background: '#ff6b00' }} title={`Supply: ${c.teacherSupply}`} />
                    </div>
                    <span style={{ fontSize: '11px', fontWeight: 700, width: '54px', textAlign: 'right' }}>{c.studentDemand}/{c.teacherSupply}</span>
                  </div>
                ))}
              </div>

              {/* Chart 2: Subject Demand */}
              <div className="panel">
                <div className="panel-header">
                  <h3>Subject Demand Breakdown</h3>
                  <span className="badge">Top Subjects</span>
                </div>
                {(overview.subjectAnalytics || []).length === 0 ? (
                  <p style={{ fontSize: '12.5px', color: '#5a657d', padding: '12px 0' }}>No subject demand data yet.</p>
                ) : (overview.subjectAnalytics || []).map((s, idx) => (
                  <div key={idx} className="chart-bar-row">
                    <div className="chart-bar-label">{s.subject}</div>
                    <div className="chart-bar-track">
                      <div className="chart-bar-fill" style={{ width: `${Math.min(100, (s.studentDemand || 0) * 2.8)}%`, background: 'linear-gradient(90deg, #0a1f5c, #ff6b00)' }} />
                    </div>
                    <span style={{ fontSize: '11px', fontWeight: 700, width: '40px', textAlign: 'right' }}>{s.studentDemand}</span>
                  </div>
                ))}
              </div>

              {/* Chart 3: Lead Conversion Rate (SVG Ring) */}
              <div className="panel">
                <div className="panel-header">
                  <h3>Lead Conversion Rate</h3>
                  <span className="badge badge-green">Demo → Active</span>
                </div>
                {(() => {
                  const rate = Number(overview.leadConversionRate ?? 0);
                  const circumference = 2 * Math.PI * 42;
                  const dashOffset = circumference * (1 - Math.min(100, rate) / 100);
                  return (
                    <div style={{ display: 'flex', alignItems: 'center', gap: '20px', padding: '6px 0' }}>
                      <svg width="110" height="110" viewBox="0 0 110 110">
                        <circle cx="55" cy="55" r="42" fill="none" stroke="#eef2f9" strokeWidth="12" />
                        <circle
                          cx="55" cy="55" r="42" fill="none" stroke="#ff6b00" strokeWidth="12"
                          strokeDasharray={circumference} strokeDashoffset={dashOffset}
                          strokeLinecap="round" transform="rotate(-90 55 55)"
                        />
                        <text x="55" y="60" textAnchor="middle" fontSize="18" fontWeight="800" fill="#0a1f5c">{rate}%</text>
                      </svg>
                      <div style={{ fontSize: '13px', color: '#5a657d', lineHeight: 1.6 }}>
                        <div><strong style={{ color: '#0a1f5c' }}>{rate}% Conversion Rate</strong></div>
                        <div>Free Demos converted to paid monthly 1-on-1 tuitions or live batches.</div>
                      </div>
                    </div>
                  );
                })()}
              </div>

              {/* Chart 4: Monthly Revenue vs Commission (SVG Bars) */}
              <div className="panel">
                <div className="panel-header">
                  <h3>Monthly Revenue vs Commission</h3>
                  <span className="badge badge-green">{platformSettings.default_commission_pct || 0}% Commission</span>
                </div>
                {(() => {
                  const trend = overview.monthlyRevenueTrend || [];
                  if (trend.length === 0) {
                    return <p style={{ fontSize: '12.5px', color: '#5a657d', padding: '12px 0' }}>No monthly revenue data yet.</p>;
                  }
                  const maxRev = Math.max(...trend.map((t) => t.revenue || 1), 1);
                  return (
                    <svg width="100%" height="130" viewBox="0 0 320 130">
                      {trend.map((item, idx) => {
                        const x = 18 + idx * 60;
                        const revH = Math.max(12, ((item.revenue || 0) / maxRev) * 84);
                        const comH = Math.max(6, ((item.commission || 0) / maxRev) * 84);
                        return (
                          <g key={item.month}>
                            <rect x={x} y={102 - revH} width="20" height={revH} rx="4" fill="#0a1f5c" />
                            <rect x={x + 22} y={102 - comH} width="14" height={comH} rx="4" fill="#ff6b00" />
                            <text x={x + 18} y="120" textAnchor="middle" fontSize="11" fill="#5a657d">{item.month}</text>
                          </g>
                        );
                      })}
                    </svg>
                  );
                })()}
              </div>
            </div>

            <div className="panel">
              <div className="panel-header">
                <h3>City & Subject Demand vs Supply Heatmap</h3>
                <span className="badge badge-blue">Live Intelligence</span>
              </div>
              <div className="table-wrap"><table>
                <thead>
                  <tr><th>City</th><th>Locality</th><th>Subject & Class</th><th>Open Demand</th><th>Verified Tutors</th><th>Action</th></tr>
                </thead>
                <tbody>
                  {(overview.demandSupplyBreakdown || []).map((row, i) => (
                    <tr key={i}>
                      <td><strong>{row.city}</strong></td>
                      <td>{row.locality}</td>
                      <td>{row.subject}</td>
                      <td><span className="badge badge-red">{row.openDemand} Students</span></td>
                      <td><span className="badge badge-green">{row.verifiedTutors} Tutors</span></td>
                      <td>
                        <button className="btn btn-orange" onClick={() => { setTab('unmatched'); showNotification(`Viewing open demand for ${row.subject}`); }}>
                          Match Tutors
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table></div>
            </div>
          </>
        )}

        {/* Tab: Categories & Exams Control */}
        {tab === 'categories' && (
          <div className="panel">
            <div className="panel-header">
              <h3>Exam Categories, Sub-Categories & Subjects Control</h3>
              <span className="badge badge-green">{catalogCats.length} Tracks</span>
            </div>
            <form onSubmit={handleAddCategory} className="filter-bar" style={{ marginBottom: '16px' }}>
              <select className="input-control" value={newCat.parentName} onChange={(e) => setNewCat({ ...newCat, parentName: e.target.value })}>
                <option value="School Classes">School Classes</option>
                <option value="JEE">JEE</option>
                <option value="NEET">NEET</option>
                <option value="UPSC">UPSC</option>
                <option value="One Day Exams">One Day Exams</option>
              </select>
              <input className="input-control" placeholder="Sub-Category (e.g., SSC CGL, Class 10)" value={newCat.subName} onChange={(e) => setNewCat({ ...newCat, subName: e.target.value })} />
              <input className="input-control" style={{ minWidth: '240px' }} placeholder="Subjects CSV (e.g., Maths, Reasoning)" value={newCat.subjectsCsv} onChange={(e) => setNewCat({ ...newCat, subjectsCsv: e.target.value })} />
              <button type="submit" className="btn btn-orange">+ Add Category</button>
            </form>
            <div className="table-wrap"><table>
              <thead>
                <tr><th>Parent</th><th>Sub-Category</th><th>Subjects</th><th>Status</th><th>Action</th></tr>
              </thead>
              <tbody>
                {catalogCats.map((c) => (
                  <tr key={c.id}>
                    <td><strong>{c.parentName}</strong></td>
                    <td>{c.subName}</td>
                    <td><small>{c.subjectsCsv}</small></td>
                    <td><span className={`badge ${c.isActive ? 'badge-green' : 'badge-red'}`}>{c.isActive ? 'Active' : 'Hidden'}</span></td>
                    <td>
                      <button type="button" className="btn btn-outline" style={{ marginRight: '6px' }} onClick={() => handleToggleCategory(c)}>{c.isActive ? 'Disable' : 'Enable'}</button>
                      <button type="button" className="btn btn-reject" onClick={() => handleDeleteCategory(c.id)}>Delete</button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table></div>
          </div>
        )}

        {/* Tab: Student & Teacher Premium Plans */}
        {tab === 'plans' && (
          <div className="panel">
            <div className="panel-header">
              <h3>Student & Teacher Premium Plans Manager</h3>
              <span className="badge badge-blue">Live Pricing & Chat Unlock</span>
            </div>
            <form onSubmit={handleAddPremiumPlan} className="filter-bar" style={{ marginBottom: '16px' }}>
              <select className="input-control" value={newPlan.targetRole} onChange={(e) => setNewPlan({ ...newPlan, targetRole: e.target.value })}>
                <option value="Student">Student Plan</option>
                <option value="Teacher">Teacher Plan</option>
              </select>
              <input className="input-control" placeholder="Plan Name (e.g., Scholar 3-Month)" value={newPlan.planName} onChange={(e) => setNewPlan({ ...newPlan, planName: e.target.value })} />
              <input className="input-control" type="number" min="1" style={{ width: '90px' }} placeholder="Months" value={newPlan.durationMonths} onChange={(e) => setNewPlan({ ...newPlan, durationMonths: e.target.value })} />
              <input className="input-control" type="number" min="0" style={{ width: '95px' }} placeholder="Price ₹" value={newPlan.price} onChange={(e) => setNewPlan({ ...newPlan, price: e.target.value })} />
              <input className="input-control" style={{ minWidth: '200px' }} placeholder="Features Summary" value={newPlan.featuresSummary} onChange={(e) => setNewPlan({ ...newPlan, featuresSummary: e.target.value })} />
              <label style={{ fontSize: '12.5px', display: 'flex', alignItems: 'center', gap: '5px' }}>
                <input type="checkbox" checked={newPlan.allowsUnlimitedTeacherChat} onChange={(e) => setNewPlan({ ...newPlan, allowsUnlimitedTeacherChat: e.target.checked })} />
                Unlimited Chat
              </label>
              <button type="submit" className="btn btn-orange">+ Create Plan</button>
            </form>
            <div className="table-wrap"><table>
              <thead>
                <tr><th>Role</th><th>Plan Name</th><th>Duration</th><th>Price</th><th>Unlimited Chat</th><th>Features</th><th>Action</th></tr>
              </thead>
              <tbody>
                {premiumPlans.map((p) => (
                  <tr key={p.id}>
                    <td><span className={`badge ${p.targetRole === 'Teacher' ? 'badge-green' : 'badge-blue'}`}>{p.targetRole || 'Student'}</span></td>
                    <td><strong>{p.planName}</strong></td>
                    <td>{p.durationMonths} Mo</td>
                    <td>₹{p.price}</td>
                    <td><span className={`badge ${p.allowsUnlimitedTeacherChat ? 'badge-green' : ''}`}>{p.allowsUnlimitedTeacherChat ? 'Yes ✓' : 'No'}</span></td>
                    <td><small>{p.featuresSummary}</small></td>
                    <td><button type="button" className="btn btn-reject" onClick={() => handleDeletePlan(p.id)}>Delete</button></td>
                  </tr>
                ))}
              </tbody>
            </table></div>
          </div>
        )}

        {/* Tab: Content Moderation */}
        {tab === 'moderation' && (
          <div className="panel">
            <div className="panel-header">
              <h3>Content & Live Batches Moderation</h3>
              <div className="filter-bar" style={{ marginBottom: 0 }}>
                <button className={`btn ${modSubTab === 'batches' ? 'btn-orange' : 'btn-outline'}`} onClick={() => setModSubTab('batches')}>Batches ({moderation.batches?.length || 0})</button>
                <button className={`btn ${modSubTab === 'notes' ? 'btn-orange' : 'btn-outline'}`} onClick={() => setModSubTab('notes')}>Notes & PYQs ({moderation.studyMaterials?.length || 0})</button>
                <button className={`btn ${modSubTab === 'tests' ? 'btn-orange' : 'btn-outline'}`} onClick={() => setModSubTab('tests')}>Mock Tests ({moderation.mockTests?.length || 0})</button>
                <button className={`btn ${modSubTab === 'comments' ? 'btn-orange' : 'btn-outline'}`} onClick={() => setModSubTab('comments')}>Comments ({moderation.comments?.length || 0})</button>
              </div>
            </div>
            {modSubTab === 'batches' && (
              <div className="table-wrap"><table>
                <thead><tr><th>ID</th><th>Batch Title</th><th>Teacher</th><th>Subject / Class</th><th>Fee</th><th>Status</th><th>Action</th></tr></thead>
                <tbody>
                  {(moderation.batches || []).map((b) => (
                    <tr key={b.id} style={b.isDeleted ? { opacity: 0.72, background: '#fef2f2' } : undefined}>
                      <td>#{b.id}</td><td><strong>{b.title}</strong></td><td>{b.teacherName}</td><td>{b.subject} ({b.classGrade})</td><td>₹{b.monthlyFee}</td>
                      <td>
                        {b.isDeleted ? (
                          <span className="badge badge-red" title={b.deletedAt ? `Deleted at ${new Date(b.deletedAt).toLocaleString()}` : ''}>
                            DELETED ({b.deletedByRole || 'Teacher'})
                          </span>
                        ) : (
                          <span className={`badge ${b.isActive ? 'badge-green' : 'badge-red'}`}>{b.isActive ? 'Active' : 'Hidden'}</span>
                        )}
                      </td>
                      <td>{!b.isDeleted && <button className="btn btn-outline" onClick={() => handleToggleContent('Batch', b.id)}>{b.isActive ? 'Hide' : 'Activate'}</button>}</td>
                    </tr>
                  ))}
                </tbody>
              </table></div>
            )}
            {modSubTab === 'notes' && (
              <div className="table-wrap"><table>
                <thead><tr><th>ID</th><th>Title</th><th>Subject / Class</th><th>Price</th><th>Status</th><th>Action</th></tr></thead>
                <tbody>
                  {(moderation.studyMaterials || []).map((m) => (
                    <tr key={m.id} style={m.isDeleted ? { opacity: 0.72, background: '#fef2f2' } : undefined}>
                      <td>#{m.id}</td><td><strong>{m.title}</strong></td><td>{m.subject} ({m.classGrade})</td><td>{m.price ? `₹${m.price}` : 'FREE'}</td>
                      <td>
                        {m.isDeleted ? (
                          <span className="badge badge-red">DELETED ({m.deletedByRole || 'Teacher'})</span>
                        ) : (
                          <span className={`badge ${m.isActive !== false ? 'badge-green' : 'badge-red'}`}>{m.isActive !== false ? 'Active' : 'Hidden'}</span>
                        )}
                      </td>
                      <td>{!m.isDeleted && <button className="btn btn-outline" onClick={() => handleToggleContent('StudyMaterial', m.id)}>{m.isActive !== false ? 'Hide' : 'Activate'}</button>}</td>
                    </tr>
                  ))}
                </tbody>
              </table></div>
            )}
            {modSubTab === 'tests' && (
              <div className="table-wrap"><table>
                <thead><tr><th>ID</th><th>Test Title</th><th>Subject / Class</th><th>Price</th><th>Status</th><th>Action</th></tr></thead>
                <tbody>
                  {(moderation.mockTests || []).map((t) => (
                    <tr key={t.id} style={t.isDeleted ? { opacity: 0.72, background: '#fef2f2' } : undefined}>
                      <td>#{t.id}</td><td><strong>{t.title}</strong></td><td>{t.subject} ({t.classGrade})</td><td>{t.price ? `₹${t.price}` : 'FREE'}</td>
                      <td>
                        {t.isDeleted ? (
                          <span className="badge badge-red">DELETED ({t.deletedByRole || 'Teacher'})</span>
                        ) : (
                          <span className={`badge ${t.isActive !== false ? 'badge-green' : 'badge-red'}`}>{t.isActive !== false ? 'Active' : 'Hidden'}</span>
                        )}
                      </td>
                      <td>{!t.isDeleted && <button className="btn btn-outline" onClick={() => handleToggleContent('MockTest', t.id)}>{t.isActive !== false ? 'Hide' : 'Activate'}</button>}</td>
                    </tr>
                  ))}
                </tbody>
              </table></div>
            )}
            {modSubTab === 'comments' && (
              <div className="table-wrap"><table>
                <thead><tr><th>ID</th><th>User</th><th>Item</th><th>Comment</th><th>Action</th></tr></thead>
                <tbody>
                  {(moderation.comments || []).map((c) => (
                    <tr key={c.id}>
                      <td>#{c.id}</td><td><strong>{c.userName}</strong></td><td>{c.itemType} #{c.itemId}</td><td>{c.commentText}</td>
                      <td><button className="btn btn-reject" onClick={() => handleToggleContent('Comment', c.id)}>Delete Spam</button></td>
                    </tr>
                  ))}
                </tbody>
              </table></div>
            )}
          </div>
        )}

        {/* Tab 2: Unmatched Requirements */}
        {tab === 'unmatched' && (
          <div className="panel">
            <div className="panel-header">
              <h3>Unmatched Student Requirements Queue</h3>
              <span className="badge">{unmatched.length} Pending Matching</span>
            </div>
            <div className="table-wrap"><table>
              <thead>
                <tr><th>Req ID</th><th>Student</th><th>Subject & Class</th><th>Location</th><th>Monthly Budget</th><th>Timing</th><th>Action</th></tr>
              </thead>
              <tbody>
                {unmatched.map((r) => (
                  <tr key={r.id}>
                    <td>#{r.id}</td>
                    <td><strong>{r.studentName}</strong></td>
                    <td>{r.subject} ({r.classGrade})</td>
                    <td>{r.locality}, {r.city}</td>
                    <td>₹{r.budgetMin} – ₹{r.budgetMax}</td>
                    <td>{r.preferredTiming}</td>
                    <td>
                      <button className="btn btn-orange" onClick={() => { setActiveModal('assign'); setModalData(r); }}>
                        Manually Assign Tutor
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table></div>
          </div>
        )}

        {/* Tab 3: Document Verification Queue */}
        {tab === 'docs' && (
          <div className="panel">
            <div className="panel-header">
              <h3>Teacher Document Verification Queue (4-Level Badging)</h3>
              <span className="badge badge-green">Audit Log Enforced</span>
            </div>
            <div className="table-wrap"><table>
              <thead>
                <tr><th>Doc ID</th><th>Teacher Name</th><th>City</th><th>Document Type</th><th>File Link</th><th>Status</th><th>Decision</th></tr>
              </thead>
              <tbody>
                {docs.map((d) => (
                  <tr key={d.id}>
                    <td>#{d.id}</td>
                    <td><strong>{d.teacherName}</strong></td>
                    <td>{d.city}</td>
                    <td>{d.docType}</td>
                    <td>
                      <a href={d.docUrl} target="_blank" rel="noreferrer" style={{ color: '#0a1f5c', fontWeight: 600 }}>
                        View Document ↗
                      </a>
                    </td>
                    <td>
                      <span className={`badge ${d.status === 'Approved' ? 'badge-green' : d.status === 'Rejected' ? 'badge-red' : ''}`}>
                        {d.status}
                      </span>
                    </td>
                    <td>
                      {d.status === 'Pending' ? (
                        <>
                          <button className="btn btn-approve" onClick={() => handleDocReview(d.id, 'Approved')}>Approve</button>
                          <button className="btn btn-reject" onClick={() => { setActiveModal('docReview'); setModalData(d); }}>Reject</button>
                        </>
                      ) : (
                        <span style={{ fontSize: '12px', color: '#5a657d' }}>Processed</span>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table></div>
          </div>
        )}

        {/* Tab 4: Users Management */}
        {tab === 'users' && (
          <div className="panel">
            <div className="panel-header">
              <h3>User Management (Students & Teacher Partners)</h3>
              <div className="filter-bar">
                <input
                  type="text"
                  placeholder="Search by name, mobile, city..."
                  value={userSearch}
                  onChange={(e) => setUserSearch(e.target.value)}
                  className="input-control"
                  style={{ width: '240px' }}
                />
                <select value={userRoleFilter} onChange={(e) => setUserRoleFilter(e.target.value)} className="input-control">
                  <option value="">All Roles</option>
                  <option value="Student">Students</option>
                  <option value="Teacher">Teachers</option>
                </select>
                <button type="button" className="btn btn-outline" onClick={fetchUsers}>↻ Refresh</button>
              </div>
            </div>
            <div className="table-wrap"><table>
              <thead>
                <tr><th>User ID</th><th>Name</th><th>Role</th><th>Mobile</th><th>City</th><th>Tier / Badges</th><th>Status</th><th>Action</th></tr>
              </thead>
              <tbody>
                {filteredUsers.map((u) => (
                  <tr key={u.id}>
                    <td>#{u.id}</td>
                    <td>
                      <strong>{u.fullName}</strong>
                      {u.email && <div style={{ fontSize: '11.5px', color: '#5a657d' }}>{u.email}</div>}
                    </td>
                    <td><span className={`badge ${u.role === 'Teacher' ? 'badge-green' : 'badge-blue'}`}>{u.role}</span></td>
                    <td>{u.mobileNumber}</td>
                    <td>{u.city}</td>
                    <td>
                      <small>{u.subscriptionTier || 'Free'}</small>
                      {u.role === 'Teacher' && (
                        <>
                          {u.verificationStatus && (
                            <div style={{ fontSize: '11px', fontWeight: 700, color: u.verificationStatus === 'Verified' ? '#15803d' : '#ff6b00' }}>
                              Status: {u.verificationStatus}
                            </div>
                          )}
                          <div style={{ fontSize: '11px', color: '#15803d', fontWeight: 600 }}>
                            {u.verificationBadges?.idVerified ? 'ID✓ ' : 'ID✗ '}
                            {u.verificationBadges?.qualificationVerified ? 'Qual✓ ' : 'Qual✗ '}
                            {u.verificationBadges?.backgroundVerified ? 'BG✓' : 'BG✗'}
                          </div>
                          {u.resumeUrl && (
                            <div style={{ marginTop: '3px' }}>
                              <a
                                href={u.resumeUrl.startsWith('http') ? u.resumeUrl : `${ROOT_API.replace(/\/api$/, '')}${u.resumeUrl.startsWith('/') ? '' : '/'}${u.resumeUrl}`}
                                target="_blank"
                                rel="noreferrer"
                                className="badge badge-blue"
                                style={{ textDecoration: 'none', fontSize: '10.5px' }}
                              >
                                View Resume (PDF) ↗
                              </a>
                            </div>
                          )}
                        </>
                      )}
                    </td>
                    <td>
                      <span className={`badge ${u.isSuspended ? 'badge-red' : 'badge-green'}`}>
                        {u.isSuspended ? 'Suspended' : 'Active'}
                      </span>
                    </td>
                    <td>
                      {u.role?.toLowerCase() === 'teacher' && (
                        <>
                          {u.verificationStatus !== 'Verified' && (
                            <button
                              className="btn btn-approve"
                              style={{ marginRight: '6px' }}
                              onClick={async () => {
                                await authFetch(`${API_BASE}/teachers/${u.id}/verify-badges`, {
                                  method: 'POST',
                                  headers: { 'Content-Type': 'application/json' },
                                  body: JSON.stringify({ mobileVerified: true, idVerified: true, qualificationVerified: true, backgroundVerified: true }),
                                });
                                showNotification(`Teacher ${u.fullName} verified!`);
                                fetchUsers();
                              }}
                            >
                              Verify Teacher
                            </button>
                          )}
                          <button
                            className="btn btn-outline"
                            style={{ marginRight: '6px' }}
                            onClick={() => openTeacherHistory(u.id)}
                          >
                            📜 Full History
                          </button>
                          <button
                            className="btn btn-outline"
                            style={{ marginRight: '6px' }}
                            onClick={() => {
                              const b = u.verificationBadges || { mobileVerified: true, idVerified: false, qualificationVerified: false, backgroundVerified: false };
                              setModalData({ ...u, ...b });
                              setActiveModal('verifyBadges');
                            }}
                          >
                            Badges
                          </button>
                        </>
                      )}
                      <button
                        className={`btn ${u.isSuspended ? 'btn-approve' : 'btn-reject'}`}
                        onClick={() => { setActiveModal('userStatus'); setModalData(u); }}
                      >
                        {u.isSuspended ? 'Reactivate' : 'Suspend'}
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table></div>
          </div>
        )}

        {/* Tab 5: Payouts, UPI Settings & Payment Proofs */}
        {tab === 'payouts' && (
          <>
            <div className="panel" style={{ marginBottom: '18px' }}>
              <div className="panel-header">
                <h3>Admin Payment QR, UPI ID, Number & Approval Message</h3>
                <span className="badge badge-blue">Central Admin UPI</span>
              </div>
              <form onSubmit={handleSaveAdminPaySettings} className="settings-grid" style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fit, minmax(240px, 1fr))', gap: '12px' }}>
                <div>
                  <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Admin UPI ID</label>
                  <input className="input-control" style={{ width: '100%' }} value={adminPaySettings.paymentUpiId} onChange={(e) => setAdminPaySettings((p) => ({ ...p, paymentUpiId: e.target.value }))} />
                </div>
                <div>
                  <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Admin Phone Number</label>
                  <input className="input-control" style={{ width: '100%' }} value={adminPaySettings.paymentPhone} onChange={(e) => setAdminPaySettings((p) => ({ ...p, paymentPhone: e.target.value }))} />
                </div>
                <div>
                  <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '6px' }}>Live Branded UPI QR Preview</label>
                  <div className="upi-qr-card">
                    <div className="upi-qr-card-header">SCAN &amp; PAY WITH ANY UPI APP</div>
                    <div className="upi-qr-card-body">
                      <div className="upi-qr-frame">
                        {(() => {
                          const rawQr = (adminPaySettings.paymentQrUrl || '').trim();
                          const apiOrigin = ROOT_API.replace(/\/api$/, '');
                          const resolvedQr = rawQr
                            ? (rawQr.startsWith('http') ? rawQr : `${apiOrigin}${rawQr.startsWith('/') ? '' : '/'}${rawQr}`)
                            : `https://api.qrserver.com/v1/create-qr-code/?size=200x200&data=${encodeURIComponent(`upi://pay?pa=${adminPaySettings.paymentUpiId || 'your-upi@bank'}&pn=TutorSetu%20India&cu=INR`)}`;
                          return <img src={resolvedQr} alt="Admin UPI QR" />;
                        })()}
                      </div>
                      <div><span className="upi-pill">{adminPaySettings.paymentUpiId || 'Not configured'}</span></div>
                      <div style={{ fontSize: '11.5px', color: '#5a657d', marginTop: '4px', fontWeight: 600 }}>
                        Phone: {adminPaySettings.paymentPhone || 'Not configured'}
                      </div>
                    </div>
                  </div>
                  <div style={{ marginTop: '10px' }}>
                    <label className="upload-qr-label">
                      <span>📷 {uploadingAdminQr ? 'Uploading QR...' : 'Upload / Change Admin QR Photo'}</span>
                      <input type="file" accept="image/png,image/jpeg,image/jpg" onChange={handleUploadAdminQr} style={{ display: 'none' }} disabled={uploadingAdminQr} />
                    </label>
                    {adminPaySettings.paymentQrUrl && (
                      <div style={{ fontSize: '11.5px', color: '#15803d', fontWeight: 600, marginTop: '4px' }}>
                        ✓ Custom QR attached (click Save Admin UPI Settings)
                      </div>
                    )}
                  </div>
                </div>
                <div style={{ gridColumn: '1 / -1' }}>
                  <label style={{ display: 'block', fontSize: '12px', fontWeight: 700, marginBottom: '4px' }}>Approval Message Shown to Students & Teachers</label>
                  <textarea rows="2" className="input-control" style={{ width: '100%' }} value={adminPaySettings.paymentApprovalMessage} onChange={(e) => setAdminPaySettings((p) => ({ ...p, paymentApprovalMessage: e.target.value }))} />
                </div>
                <div>
                  <button type="submit" className="btn btn-orange">Save Admin UPI Settings</button>
                </div>
              </form>
            </div>

            <div className="panel" style={{ marginBottom: '18px' }}>
              <div className="panel-header">
                <h3>Manual Payment Proofs & Udhar Khata Approvals</h3>
                <div className="filter-bar">
                  <button className={`btn ${proofFilter === 'Admin' ? 'btn-orange' : 'btn-outline'}`} onClick={() => setProofFilter('Admin')}>Student → Admin (Subscriptions)</button>
                  <button className={`btn ${proofFilter === 'TeacherCommission' ? 'btn-orange' : 'btn-outline'}`} onClick={() => setProofFilter('TeacherCommission')}>Teacher → Admin (Udhar Khata)</button>
                  <button className={`btn ${proofFilter === 'Teacher' ? 'btn-orange' : 'btn-outline'}`} onClick={() => setProofFilter('Teacher')}>Student → Teacher (Audit Log)</button>
                </div>
              </div>
              <div className="table-wrap"><table>
                <thead>
                  <tr><th>ID</th><th>Payer</th><th>Teacher</th><th>Item Bought</th><th>Amount</th><th>10% Fee</th><th>Payer UPI & Phone</th><th>Screenshot</th><th>Status</th><th>Decision</th></tr>
                </thead>
                <tbody>
                  {paymentProofs.filter((p) => p.payType === proofFilter || p.payeeType === proofFilter).map((p) => (
                    <tr key={p.id}>
                      <td>#{p.id}</td>
                      <td><strong>{p.payerName}</strong><br /><small>{p.payerRole}</small></td>
                      <td>{p.teacherName || 'Platform Admin'}</td>
                      <td>{p.itemTitle} <small>({p.itemType})</small></td>
                      <td><strong>₹{Number(p.amount || 0).toLocaleString()}</strong></td>
                      <td>₹{Number(p.commissionAmount || 0).toLocaleString()}</td>
                      <td><code>{p.payerUpiId}</code><br /><small>{p.payerPhone}</small></td>
                      <td>
                        <button className="btn btn-outline" onClick={() => { setModalData(p); setActiveModal('viewProofScreenshot'); }}>
                          View Screenshot
                        </button>
                      </td>
                      <td>
                        <span className={`badge ${p.status === 'Approved' ? 'badge-green' : p.status === 'Rejected' ? 'badge-red' : 'badge-orange'}`}>
                          {p.status}
                        </span>
                      </td>
                      <td>
                        {p.status === 'Pending' ? (
                          <>
                            <button className="btn btn-approve" style={{ marginRight: '6px' }} onClick={() => handleReviewPaymentProof(p.id, 'Approved')}>Verify & Unlock</button>
                            <button className="btn btn-reject" onClick={() => handleReviewPaymentProof(p.id, 'Rejected')}>Reject</button>
                          </>
                        ) : (
                          <span style={{ fontSize: '12px', color: '#5a657d' }}>{p.status}</span>
                        )}
                      </td>
                    </tr>
                  ))}
                  {paymentProofs.filter((p) => p.payeeType === proofFilter).length === 0 && (
                    <tr><td colSpan="10" style={{ textAlign: 'center', color: '#5a657d', padding: '16px' }}>No payment proofs in this category yet.</td></tr>
                  )}
                </tbody>
              </table></div>
            </div>

            <div className="panel">
              <div className="panel-header">
                <h3>Teacher Payouts Queue (From Verified Admin UPI Sales)</h3>
                <span className="badge badge-green">{payoutsQueue.filter((x) => x.status === 'Pending').length} Pending Payouts</span>
              </div>
              <div className="table-wrap"><table>
                <thead>
                  <tr><th>ID</th><th>Teacher</th><th>Item</th><th>Gross</th><th>Comm.</th><th>Net Payout</th><th>Teacher UPI / QR</th><th>Status</th><th>Action</th></tr>
                </thead>
                <tbody>
                  {payoutsQueue.map((p) => (
                    <tr key={p.id}>
                      <td>#{p.id}</td>
                      <td><strong>{p.teacherName}</strong><br /><small>{p.teacherMobile}</small></td>
                      <td>{p.itemTitle || '-'}</td>
                      <td>₹{Number(p.grossAmount || 0).toFixed(0)}</td>
                      <td>₹{Number(p.commissionAmount || 0).toFixed(0)}</td>
                      <td><strong>₹{Number(p.netAmount || 0).toFixed(0)}</strong></td>
                      <td>
                        <code>{p.teacherUpiId || 'Not set'}</code>
                        {p.teacherQrUrl && (
                          <div><a href={p.teacherQrUrl.startsWith('http') ? p.teacherQrUrl : `${ROOT_API.replace(/\/api$/, '')}${p.teacherQrUrl}`} target="_blank" rel="noreferrer" style={{ fontSize: '11px' }}>View QR</a></div>
                        )}
                      </td>
                      <td><span className={`badge ${p.status === 'Paid' ? 'badge-green' : 'badge-orange'}`}>{p.status}</span></td>
                      <td>
                        {p.status !== 'Paid' ? (
                          <button className="btn btn-approve" onClick={() => openModal('markPayoutPaid', p)}>Mark Paid</button>
                        ) : (
                          <small style={{ color: '#15803d', fontWeight: 700 }}>Paid ({p.settlementReference})</small>
                        )}
                      </td>
                    </tr>
                  ))}
                  {payoutsQueue.length === 0 && (
                    <tr><td colSpan="9" style={{ textAlign: 'center', color: '#5a657d', padding: '16px' }}>No teacher payouts queued yet.</td></tr>
                  )}
                </tbody>
              </table></div>
            </div>
          </>
        )}

        {/* Tab 6: 14-Day Replacement Guarantee */}
        {tab === 'complaints' && (
          <div className="panel">
            <div className="panel-header">
              <h3>14-Day Zero-Question Replacement Guarantee Claims</h3>
              <span className="badge badge-orange">{complaints.length} Tickets</span>
            </div>
            <div className="table-wrap"><table>
              <thead>
                <tr><th>Ticket ID</th><th>Student</th><th>Current Tutor</th><th>Reason for Replacement</th><th>Subject</th><th>Status</th><th>Decision</th></tr>
              </thead>
              <tbody>
                {complaints.map((c) => (
                  <tr key={c.id}>
                    <td>#{c.id}</td>
                    <td><strong>{c.studentName}</strong></td>
                    <td>{c.teacherName}</td>
                    <td style={{ maxWidth: '280px' }}>{c.reason}</td>
                    <td>{c.requestedNewSubject}</td>
                    <td>
                      <span className={`badge ${c.status === 'Approved' ? 'badge-green' : c.status === 'Rejected' ? 'badge-red' : ''}`}>{c.status}</span>
                    </td>
                    <td>
                      {c.status === 'Pending' ? (
                        <button className="btn btn-orange" onClick={() => { setActiveModal('resolveComplaint'); setModalData(c); }}>
                          Resolve & Match New Tutor
                        </button>
                      ) : (
                        <span style={{ fontSize: '12px', color: '#5a657d' }}>Resolved</span>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table></div>
          </div>
        )}

        {/* Tab 7: Promo Codes */}
        {tab === 'promos' && (
          <div className="panel">
            <div className="panel-header">
              <h3>Promotional Discount Codes</h3>
              <button className="btn btn-orange" onClick={() => setActiveModal('addPromo')}>+ Create New Promo Code</button>
            </div>
            <div className="table-wrap"><table>
              <thead>
                <tr><th>Promo Code</th><th>Discount %</th><th>Max Cap</th><th>Valid Until</th><th>Status</th></tr>
              </thead>
              <tbody>
                {promos.map((p) => (
                  <tr key={p.id}>
                    <td><code><strong>{p.code}</strong></code></td>
                    <td>{p.discountPercent}% OFF</td>
                    <td>₹{p.maxDiscount}</td>
                    <td>{p.validUntil}</td>
                    <td><span className="badge badge-green">Active ✓</span></td>
                  </tr>
                ))}
              </tbody>
            </table></div>
          </div>
        )}

        {/* Tab 8: Batches & YouTube Live Monitor */}
        {tab === 'batches' && (
          <div className="panel">
            <div className="panel-header">
              <h3>Course Batches & YouTube Unlisted Live Streams Monitor</h3>
              <div style={{ display: 'flex', gap: '8px', alignItems: 'center' }}>
                <span className="badge badge-red">● Live & Archive Monitor</span>
                <button type="button" className="btn btn-outline btn-sm" onClick={fetchBatches}>↻ Refresh</button>
              </div>
            </div>
            <div className="table-wrap"><table>
              <thead>
                <tr><th>Batch Title</th><th>Mentor</th><th>Fee & Schedule</th><th>Enrolled</th><th>Latest Live Session</th><th>Status / Stream</th></tr>
              </thead>
              <tbody>
                {batches.map((b) => {
                  const latest = Array.isArray(b.liveSessions) && b.liveSessions.length > 0 ? b.liveSessions[0] : null;
                  return (
                    <tr key={b.id} style={b.isDeleted ? { opacity: 0.72, background: '#fef2f2' } : undefined}>
                      <td>
                        <strong>{b.title}</strong>
                        <div style={{ fontSize: '11.5px', color: '#64748b' }}>{b.subject} • {b.classGrade}</div>
                      </td>
                      <td>{b.teacherName}</td>
                      <td>
                        <strong>{Number(b.monthlyFee || 0) <= 0 ? 'FREE' : `₹${b.monthlyFee}`}</strong>
                        <div style={{ fontSize: '11.5px', color: '#64748b' }}>{b.scheduleText || 'Flexible'}</div>
                      </td>
                      <td>{b.enrolledStudents ?? 0} / {b.maxStudents ?? 0}</td>
                      <td>{latest ? latest.sessionTitle : <span style={{ color: '#94a3b8' }}>No sessions yet</span>}</td>
                      <td>
                        {b.isDeleted ? (
                          <div>
                            <span className="badge badge-red">DELETED ({b.deletedByRole || 'Teacher'})</span>
                            {b.deletedAt && <div style={{ fontSize: '11px', color: '#b91c1c' }}>{new Date(b.deletedAt).toLocaleDateString()}</div>}
                          </div>
                        ) : latest?.isLiveNow ? (
                          <a href={latest.youtubeUnlistedUrl} target="_blank" rel="noreferrer" className="badge badge-red" style={{ textDecoration: 'none' }}>
                            🔴 LIVE NOW (Unlisted)
                          </a>
                        ) : (
                          <span className={`badge ${b.isActive ? 'badge-green' : 'badge-red'}`}>
                            {b.isActive ? 'ACTIVE' : 'HIDDEN'}
                          </span>
                        )}
                      </td>
                    </tr>
                  );
                })}
                {batches.length === 0 && (
                  <tr><td colSpan="6" style={{ textAlign: 'center', color: '#64748b' }}>No batches found yet.</td></tr>
                )}
              </tbody>
            </table></div>
          </div>
        )}

        {/* Notifications, News & Auto-Message Templates */}
        {tab === 'notifications' && (
          <div style={{ display: 'grid', gap: '18px' }}>
            <div className="panel">
              <div className="panel-header">
                <h3>📢 Send News, Announcements, Offers & Direct Alerts</h3>
              </div>
              <form onSubmit={handleSendNotification} style={{ display: 'grid', gap: '10px', maxWidth: '760px' }}>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: '10px' }}>
                  <select className="input-control" value={notifForm.targetRole} onChange={(e) => setNotifForm({ ...notifForm, targetRole: e.target.value })}>
                    <option value="all">All Users (Students & Teachers)</option>
                    <option value="student">All Students Only</option>
                    <option value="teacher">All Teachers Only</option>
                    <option value="user">Specific User (by User ID)</option>
                  </select>
                  {notifForm.targetRole === 'user' && (
                    <input className="input-control" type="number" required placeholder="User ID #" value={notifForm.userId} onChange={(e) => setNotifForm({ ...notifForm, userId: e.target.value })} style={{ width: '140px' }} />
                  )}
                  <select className="input-control" value={notifForm.type} onChange={(e) => setNotifForm({ ...notifForm, type: e.target.value })}>
                    <option value="news">📰 News / Update</option>
                    <option value="announcement">📣 Announcement</option>
                    <option value="offer">🎁 Offer / Discount</option>
                    <option value="system">⚙️ System Alert</option>
                  </select>
                </div>
                <input className="input-control" required placeholder="Notification Title *" value={notifForm.title} onChange={(e) => setNotifForm({ ...notifForm, title: e.target.value })} />
                <textarea className="input-control" rows="3" required placeholder="Write notification message in English or Hindi..." value={notifForm.message} onChange={(e) => setNotifForm({ ...notifForm, message: e.target.value })} />
                <div>
                  <button type="submit" className="btn btn-orange" disabled={sendingNotif}>
                    {sendingNotif ? 'Sending...' : '🚀 Send Notification Now'}
                  </button>
                </div>
              </form>
            </div>

            <div className="panel">
              <div className="panel-header">
                <h3>✉️ Editable Payment & System Auto-Message Templates</h3>
                <span className="badge badge-blue">Variables: {'{student_name}'}, {'{teacher_name}'}, {'{item_title}'}, {'{amount}'}</span>
              </div>
              <div style={{ display: 'grid', gap: '12px' }}>
                {notifTemplates.map((tpl) => (
                  <div key={tpl.id} style={{ border: '1px solid #e2e8f0', borderRadius: '10px', padding: '12px', background: '#f8fafc' }}>
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '8px', flexWrap: 'wrap', gap: '8px' }}>
                      <code style={{ fontWeight: 700, color: '#0a1f5c' }}>{tpl.templateKey}</code>
                      <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '12.5px', fontWeight: 600 }}>
                        <input
                          type="checkbox"
                          checked={!!tpl.isActive}
                          onChange={(e) => setNotifTemplates(notifTemplates.map((x) => (x.id === tpl.id ? { ...x, isActive: e.target.checked } : x)))}
                        />
                        Auto-Send Active
                      </label>
                    </div>
                    <input
                      className="input-control"
                      style={{ width: '100%', marginBottom: '8px' }}
                      value={tpl.title}
                      onChange={(e) => setNotifTemplates(notifTemplates.map((x) => (x.id === tpl.id ? { ...x, title: e.target.value } : x)))}
                    />
                    <textarea
                      className="input-control"
                      rows="2"
                      style={{ width: '100%', marginBottom: '8px' }}
                      value={tpl.bodyTemplate}
                      onChange={(e) => setNotifTemplates(notifTemplates.map((x) => (x.id === tpl.id ? { ...x, bodyTemplate: e.target.value } : x)))}
                    />
                    <button type="button" className="btn btn-navy btn-sm" onClick={() => handleSaveTemplate(tpl)}>💾 Save Template</button>
                  </div>
                ))}
                {notifTemplates.length === 0 && <p style={{ color: '#64748b' }}>No templates loaded yet.</p>}
              </div>
            </div>

            <div className="panel">
              <div className="panel-header">
                <h3>📜 Sent Notifications & Auto-Alerts History</h3>
                <button type="button" className="btn btn-outline btn-sm" onClick={fetchNotificationsAdmin}>↻ Refresh</button>
              </div>
              <div className="table-wrap"><table>
                <thead><tr><th>ID</th><th>Target</th><th>Type</th><th>Title & Message</th><th>Sent At</th></tr></thead>
                <tbody>
                  {notifSentHistory.map((n) => (
                    <tr key={n.id}>
                      <td>#{n.id}</td>
                      <td>
                        {n.recipientName ? (
                          <div><strong>{n.recipientName}</strong><div style={{ fontSize: '11px', color: '#64748b' }}>{n.recipientEmail || ''}</div></div>
                        ) : (
                          <span className="badge badge-blue">Broadcast: {n.targetRole}</span>
                        )}
                      </td>
                      <td><span className="badge">{n.type}</span></td>
                      <td><strong>{n.title}</strong><div style={{ fontSize: '12px', color: '#475569' }}>{n.message}</div></td>
                      <td style={{ fontSize: '12px' }}>{n.createdAt ? new Date(n.createdAt).toLocaleString() : '-'}</td>
                    </tr>
                  ))}
                  {notifSentHistory.length === 0 && (
                    <tr><td colSpan="5" style={{ textAlign: 'center', color: '#64748b' }}>No notifications sent yet.</td></tr>
                  )}
                </tbody>
              </table></div>
            </div>
          </div>
        )}

        {/* Tab 9: Immutable Audit Logs */}
        {tab === 'audit' && (
          <div className="panel">
            <div className="panel-header">
              <h3>Immutable Admin Audit Trail (Security & Compliance)</h3>
              <span className="badge badge-blue">{auditLogs.length} Records</span>
            </div>
            <div className="table-wrap"><table>
              <thead>
                <tr><th>Log ID</th><th>Admin User</th><th>Action</th><th>Target Entity</th><th>Details</th><th>IP Address</th><th>Timestamp</th></tr>
              </thead>
              <tbody>
                {auditLogs.map((log) => (
                  <tr key={log.id}>
                    <td>#{log.id}</td>
                    <td><strong>{log.adminUser}</strong></td>
                    <td><code>{log.actionType}</code></td>
                    <td>{log.entityName} #{log.entityId}</td>
                    <td>{log.changeDetails}</td>
                    <td><small>{log.ipAddress}</small></td>
                    <td><small>{log.createdAt}</small></td>
                  </tr>
                ))}
              </tbody>
            </table></div>
          </div>
        )}

        {/* Tab 10: Platform Configuration / Settings */}
        {tab === 'settings' && (
          <div className="panel">
            <div className="panel-header">
              <h3>Platform Configuration & Marketplace Rules</h3>
              <span className="badge badge-blue">SuperAdmin Only</span>
            </div>
            <form onSubmit={handleSaveSettings} className="settings-grid">
              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, marginBottom: '6px' }}>Active Subjects (Comma-Separated)</label>
                <textarea
                  rows="3"
                  className="input-control"
                  style={{ width: '100%' }}
                  value={platformSettings.active_subjects || ''}
                  onChange={(e) => setPlatformSettings({ ...platformSettings, active_subjects: e.target.value })}
                />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, marginBottom: '6px' }}>Active Classes & Competitive Tracks</label>
                <textarea
                  rows="3"
                  className="input-control"
                  style={{ width: '100%' }}
                  value={platformSettings.active_classes || ''}
                  onChange={(e) => setPlatformSettings({ ...platformSettings, active_classes: e.target.value })}
                />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, marginBottom: '6px' }}>Active Cities</label>
                <input
                  type="text"
                  className="input-control"
                  style={{ width: '100%' }}
                  value={platformSettings.active_cities || ''}
                  onChange={(e) => setPlatformSettings({ ...platformSettings, active_cities: e.target.value })}
                />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, marginBottom: '6px' }}>Default Platform Commission % (5–15%)</label>
                <input
                  type="number"
                  min="5"
                  max="15"
                  className="input-control"
                  style={{ width: '100%' }}
                  value={platformSettings.default_commission_pct || '10'}
                  onChange={(e) => setPlatformSettings({ ...platformSettings, default_commission_pct: e.target.value })}
                />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, marginBottom: '6px' }}>Replacement Guarantee Window (Days)</label>
                <input
                  type="number"
                  min="7"
                  max="30"
                  className="input-control"
                  style={{ width: '100%' }}
                  value={platformSettings.replacement_guarantee_days || '14'}
                  onChange={(e) => setPlatformSettings({ ...platformSettings, replacement_guarantee_days: e.target.value })}
                />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, marginBottom: '6px' }}>Student Referral Reward (₹)</label>
                <input
                  type="number"
                  min="0"
                  className="input-control"
                  style={{ width: '100%' }}
                  value={platformSettings.student_referral_reward || '50'}
                  onChange={(e) => setPlatformSettings({ ...platformSettings, student_referral_reward: e.target.value })}
                />
              </div>
              <div>
                <label style={{ display: 'block', fontSize: '12.5px', fontWeight: 700, marginBottom: '6px' }}>Teacher Referral Reward (₹)</label>
                <input
                  type="number"
                  min="0"
                  className="input-control"
                  style={{ width: '100%' }}
                  value={platformSettings.teacher_referral_reward || '200'}
                  onChange={(e) => setPlatformSettings({ ...platformSettings, teacher_referral_reward: e.target.value })}
                />
              </div>
              <div style={{ display: 'flex', alignItems: 'flex-end' }}>
                <button type="submit" className="btn btn-orange" style={{ padding: '10px 22px' }}>Save Platform Settings</button>
              </div>
            </form>

            <hr style={{ margin: '24px 0', border: 'none', borderTop: '1px solid #e2e8f0' }} />

            {/* Security & Change Password Card */}
            <div className="panel-header">
              <h3>Admin Security &amp; Change Password</h3>
              <span className="badge badge-blue">{adminUser?.email || loginEmail}</span>
            </div>
            <div className="filter-bar" style={{ marginBottom: '12px' }}>
              <button type="button" className={`btn ${cpMode === 'password' ? 'btn-orange' : 'btn-outline'}`} onClick={() => setCpMode('password')}>
                Verify via Current Password
              </button>
              <button type="button" className={`btn ${cpMode === 'otp' ? 'btn-orange' : 'btn-outline'}`} onClick={() => setCpMode('otp')}>
                Verify via Brevo Email OTP
              </button>
            </div>
            <form onSubmit={handleChangePassword} className="filter-bar" style={{ marginBottom: '20px' }}>
              {cpMode === 'password' ? (
                <input
                  type="password"
                  className="input-control"
                  placeholder="Current Password"
                  value={cpCurrent}
                  onChange={(e) => setCpCurrent(e.target.value)}
                />
              ) : (
                <>
                  <button type="button" className="btn btn-outline" onClick={handleSendChangePassOtp}>
                    {cpOtpSent ? 'Resend Brevo OTP' : 'Send Brevo Email OTP'}
                  </button>
                  <input
                    type="text"
                    className="input-control"
                    placeholder="6-digit Email OTP"
                    value={cpOtp}
                    onChange={(e) => setCpOtp(e.target.value)}
                  />
                </>
              )}
              <input
                type="password"
                minLength={6}
                className="input-control"
                placeholder="New Password (6+ chars)"
                value={cpNew}
                onChange={(e) => setCpNew(e.target.value)}
              />
              <button type="submit" className="btn btn-approve">Update Admin Password</button>
            </form>

            <hr style={{ margin: '24px 0', border: 'none', borderTop: '1px solid #e2e8f0' }} />

            {/* Exam Categories & Sub-Categories Manager */}
            <div className="panel-header">
              <h3>Exam Categories & Sub-Categories Manager</h3>
              <span className="badge badge-green">{catalogCats.length} Active Tracks</span>
            </div>
            <form onSubmit={handleAddCategory} className="filter-bar" style={{ marginBottom: '16px' }}>
              <select className="input-control" value={newCat.parentName} onChange={(e) => setNewCat({ ...newCat, parentName: e.target.value })}>
                <option value="School Classes">School Classes</option>
                <option value="JEE">JEE</option>
                <option value="NEET">NEET</option>
                <option value="UPSC">UPSC</option>
                <option value="One Day Exams">One Day Exams</option>
              </select>
              <input className="input-control" placeholder="Sub-Category (e.g., SSC GD, Class 10)" value={newCat.subName} onChange={(e) => setNewCat({ ...newCat, subName: e.target.value })} />
              <input className="input-control" style={{ minWidth: '240px' }} placeholder="Subjects CSV (e.g., Maths, Reasoning)" value={newCat.subjectsCsv} onChange={(e) => setNewCat({ ...newCat, subjectsCsv: e.target.value })} />
              <button type="submit" className="btn btn-orange">+ Add Category</button>
            </form>
            <div className="table-wrap"><table style={{ marginBottom: '24px' }}>
              <thead>
                <tr><th>Parent</th><th>Sub-Category</th><th>Subjects</th><th>Status</th><th>Action</th></tr>
              </thead>
              <tbody>
                {catalogCats.map((c) => (
                  <tr key={c.id}>
                    <td><strong>{c.parentName}</strong></td>
                    <td>{c.subName}</td>
                    <td><small>{c.subjectsCsv}</small></td>
                    <td><span className={`badge ${c.isActive ? 'badge-green' : 'badge-red'}`}>{c.isActive ? 'Active' : 'Hidden'}</span></td>
                    <td><button type="button" className="btn btn-outline" onClick={() => handleToggleCategory(c)}>{c.isActive ? 'Disable' : 'Enable'}</button></td>
                  </tr>
                ))}
              </tbody>
            </table></div>

            {/* Student Premium Plans Manager */}
            <div className="panel-header">
              <h3>Student App Premium Plans Manager</h3>
              <span className="badge badge-blue">Unlocks Unlimited Teacher Chat</span>
            </div>
            <form onSubmit={handleAddPremiumPlan} className="filter-bar" style={{ marginBottom: '16px' }}>
              <input className="input-control" placeholder="Plan Name (e.g., Scholar 6-Month)" value={newPlan.planName} onChange={(e) => setNewPlan({ ...newPlan, planName: e.target.value })} />
              <input className="input-control" type="number" min="1" style={{ width: '110px' }} placeholder="Months" value={newPlan.durationMonths} onChange={(e) => setNewPlan({ ...newPlan, durationMonths: e.target.value })} />
              <input className="input-control" type="number" min="0" style={{ width: '110px' }} placeholder="Price ₹" value={newPlan.price} onChange={(e) => setNewPlan({ ...newPlan, price: e.target.value })} />
              <input className="input-control" style={{ minWidth: '220px' }} placeholder="Features Summary" value={newPlan.featuresSummary} onChange={(e) => setNewPlan({ ...newPlan, featuresSummary: e.target.value })} />
              <label style={{ fontSize: '12.5px', display: 'flex', alignItems: 'center', gap: '5px' }}>
                <input type="checkbox" checked={newPlan.allowsUnlimitedTeacherChat} onChange={(e) => setNewPlan({ ...newPlan, allowsUnlimitedTeacherChat: e.target.checked })} />
                Unlimited Chat
              </label>
              <button type="submit" className="btn btn-orange">+ Create Plan</button>
            </form>
            <div className="table-wrap"><table>
              <thead>
                <tr><th>Plan Name</th><th>Duration</th><th>Price</th><th>Unlimited Chat</th><th>Features</th></tr>
              </thead>
              <tbody>
                {premiumPlans.map((p) => (
                  <tr key={p.id}>
                    <td><strong>{p.planName}</strong></td>
                    <td>{p.durationMonths} Month(s)</td>
                    <td>₹{p.price}</td>
                    <td><span className={`badge ${p.allowsUnlimitedTeacherChat ? 'badge-green' : ''}`}>{p.allowsUnlimitedTeacherChat ? 'Yes ✓' : 'No'}</span></td>
                    <td><small>{p.featuresSummary}</small></td>
                  </tr>
                ))}
              </tbody>
            </table></div>
          </div>
        )}

        {tab === 'aiStudio' && (
          <div>
            <div className="kpi-grid">
              <div className="kpi-card">
                <span className="kpi-label">Active AI Teachers</span>
                <span className="kpi-val">{aiStudioData.kpis?.activeTeachers || 0}</span>
              </div>
              <div className="kpi-card">
                <span className="kpi-label">Total Generations</span>
                <span className="kpi-val">{aiStudioData.kpis?.totalGenerations || 0}</span>
              </div>
              <div className="kpi-card">
                <span className="kpi-label">Pending Requests</span>
                <span className="kpi-val" style={{ color: '#ff6b00' }}>{aiStudioData.kpis?.pendingRequests || 0}</span>
              </div>
              <div className="kpi-card">
                <span className="kpi-label">Expiring Soon (7d)</span>
                <span className="kpi-val">{aiStudioData.kpis?.expiringSoon || 0}</span>
              </div>
            </div>

            <div className="card" style={{ marginTop: '16px' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '10px', marginBottom: '10px' }}>
                <h3 style={{ margin: 0 }}>Manage AI Studio Plans</h3>
                <button className="btn btn-primary btn-sm" onClick={() => openModal('upsertAiPlan', { name: '', priceInr: 199, credits: 25, validityDays: 30, isFreeTrial: false, isActive: true, sortOrder: 10 })}>+ Add AI Plan</button>
              </div>
              <div className="table-wrap"><table>
                <thead>
                  <tr><th>Plan Name</th><th>Price (₹)</th><th>Credits</th><th>Validity</th><th>Type</th><th>Status</th><th>Action</th></tr>
                </thead>
                <tbody>
                  {(aiStudioData.plans || []).length === 0 ? (
                    <tr><td colSpan="7" style={{ textAlign: 'center', color: '#64748b' }}>No AI Studio plans configured.</td></tr>
                  ) : (aiStudioData.plans || []).map((p) => (
                    <tr key={p.id}>
                      <td><strong>{p.name}</strong></td>
                      <td>₹{p.priceInr}</td>
                      <td>{p.credits} credits</td>
                      <td>{p.validityDays} days</td>
                      <td><span className={`badge ${p.isFreeTrial ? 'badge-green' : 'badge-blue'}`}>{p.isFreeTrial ? 'Free Trial' : 'Paid'}</span></td>
                      <td>
                        <button
                          className={`btn btn-sm ${p.isActive ? 'btn-green' : 'btn-outline'}`}
                          onClick={() => handleToggleAiPlanActive(p)}
                        >
                          {p.isActive ? 'Active ✓' : 'Inactive'}
                        </button>
                      </td>
                      <td>
                        <div style={{ display: 'flex', gap: '6px' }}>
                          <button className="btn btn-outline btn-sm" onClick={() => openModal('upsertAiPlan', p)}>Edit</button>
                          <button className="btn btn-outline btn-sm" style={{ color: '#dc2626', borderColor: '#fca5a5' }} onClick={() => handleDeleteAiPlan(p.id, p.name)}>Delete</button>
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table></div>
            </div>

            <div className="card" style={{ marginTop: '16px' }}>
              <h3>Pending AI Studio Upgrade Requests</h3>
              <div className="table-wrap"><table>
                <thead>
                  <tr><th>Teacher</th><th>Plan &amp; Amount</th><th>Quota</th><th>UTR / Screenshot / Note</th><th>Status</th><th>Action</th></tr>
                </thead>
                <tbody>
                  {(aiStudioData.requests || []).length === 0 ? (
                    <tr><td colSpan="6" style={{ textAlign: 'center', color: '#64748b' }}>No AI Studio requests yet.</td></tr>
                  ) : (aiStudioData.requests || []).map((r) => (
                    <tr key={r.id}>
                      <td><strong>{r.teacherName}</strong><br /><small>{r.teacherEmail || '-'}</small></td>
                      <td><strong>{r.requestedPlan}</strong><br /><small>₹{r.amountPaid || 0}</small></td>
                      <td>{r.requestedQuota} credits</td>
                      <td>
                        <small>UTR: {r.paymentUtr || '-'}{r.note ? ` • ${r.note}` : ''}</small>
                        {r.screenshotUrl && (
                          <div style={{ marginTop: '4px' }}>
                            <a href={resolveUploadUrl(r.screenshotUrl)} target="_blank" rel="noreferrer" className="btn btn-outline btn-sm">View Screenshot</a>
                          </div>
                        )}
                      </td>
                      <td><span className={`badge ${r.status === 'Approved' ? 'badge-green' : r.status === 'Rejected' ? 'badge-red' : 'badge-orange'}`}>{r.status}</span></td>
                      <td>
                        {r.status === 'Pending' ? (
                          <div style={{ display: 'flex', gap: '6px' }}>
                            <button className="btn btn-green btn-sm" onClick={() => openModal('resolveAiRequest', r)}>Approve</button>
                            <button className="btn btn-outline btn-sm" onClick={() => handleResolveAiRequest(r.id, 'Rejected', 0, 0, r.requestedPlan, 'Rejected by Admin')}>Reject</button>
                          </div>
                        ) : <small>{r.adminNote || '-'}</small>}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table></div>
            </div>

            <div className="card" style={{ marginTop: '16px' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '10px', marginBottom: '10px' }}>
                <h3 style={{ margin: 0 }}>Teacher AI Studio Quotas</h3>
                <input
                  className="input-control"
                  style={{ maxWidth: '260px' }}
                  placeholder="Search teacher name / email..."
                  value={aiSearch}
                  onChange={(e) => setAiSearch(e.target.value)}
                />
              </div>
              <div className="table-wrap"><table>
                <thead>
                  <tr><th>Teacher</th><th>Status</th><th>Plan</th><th>Used / Total</th><th>Expiry</th><th>Permissions</th><th>Actions</th></tr>
                </thead>
                <tbody>
                  {(aiStudioData.teachers || []).filter((t) => {
                    const q = aiSearch.trim().toLowerCase();
                    if (!q) return true;
                    return (t.fullName || '').toLowerCase().includes(q) || (t.email || '').toLowerCase().includes(q);
                  }).map((t) => (
                    <tr key={t.teacherUserId}>
                      <td><strong>{t.fullName}</strong><br /><small>{t.email} • {t.city || '-'}</small></td>
                      <td>
                        <button
                          className={`btn btn-sm ${t.isEnabled ? 'btn-green' : 'btn-outline'}`}
                          onClick={() => handleToggleAiTeacher(t)}
                        >
                          {t.isEnabled ? 'Enabled ✓' : 'Disabled'}
                        </button>
                      </td>
                      <td>{t.planName}</td>
                      <td><strong>{t.usedQuota}</strong> / {t.totalQuota}</td>
                      <td><small>{t.expiresAt ? String(t.expiresAt).split('T')[0] : 'No Expiry'}</small></td>
                      <td>
                        <small>
                          {t.canExportPdf ? 'PDF✓ ' : 'PDF✗ '}
                          {t.canExportImages ? 'IMG✓ ' : 'IMG✗ '}
                          {t.canPublishApp ? 'APP✓' : 'APP✗'}
                        </small>
                      </td>
                      <td>
                        <div style={{ display: 'flex', gap: '6px', flexWrap: 'wrap' }}>
                          <button className="btn btn-primary btn-sm" onClick={() => openModal('assignAiPlan', t)}>Assign Plan</button>
                          <button className="btn btn-navy btn-sm" onClick={() => openModal('editAiSub', t)}>Edit Quota</button>
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table></div>
            </div>

            <div className="card" style={{ marginTop: '16px' }}>
              <h3>Recent AI Usage Logs</h3>
              <div className="table-wrap"><table>
                <thead>
                  <tr><th>Teacher</th><th>Document Title</th><th>Type</th><th>Source</th><th>Items</th><th>Time</th></tr>
                </thead>
                <tbody>
                  {(aiStudioData.logs || []).length === 0 ? (
                    <tr><td colSpan="6" style={{ textAlign: 'center', color: '#64748b' }}>No AI generation logs yet.</td></tr>
                  ) : (aiStudioData.logs || []).map((l) => (
                    <tr key={l.id}>
                      <td><strong>{l.teacherName}</strong></td>
                      <td>{l.documentTitle}</td>
                      <td>{l.docType}</td>
                      <td>{l.sourceType}</td>
                      <td>{l.itemCount}</td>
                      <td><small>{String(l.createdAt).replace('T', ' ').slice(0, 16)}</small></td>
                    </tr>
                  ))}
                </tbody>
              </table></div>
            </div>
          </div>
        )}

        {tab === 'premiumCatalog' && (
          <div>
            <div className="panel">
              <div className="panel-header" style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '8px' }}>
                <div>
                  <h3 style={{ margin: 0 }}>🗂 Manage Folder Tree (Batches & Test Series)</h3>
                  <small style={{ color: '#64748b' }}>Create unlimited nested folders/classes, thumbnails, visibility scope (Both / Batches Only / Test Series Only), and sort order.</small>
                </div>
                <div style={{ display: 'flex', gap: '8px', flexWrap: 'wrap' }}>
                  <button
                    type="button"
                    className="btn btn-orange btn-sm"
                    onClick={() => {
                      setTaxNodeForm({ id: null, parentId: '', name: '', scope: 'BOTH', thumbnailUrl: '', accentColor: '#0A1F5C', sortOrder: (taxonomyData.tree || []).length + 1, isActive: true });
                      openModal('taxNodeModal', {});
                    }}
                  >
                    + Add Root Tab
                  </button>
                  <button type="button" className="btn btn-outline btn-sm" onClick={() => setShowDeletedTaxNodes((s) => !s)}>
                    {showDeletedTaxNodes ? 'Hide Deleted Folders' : `Deleted Archive (${(taxonomyData.deletedNodes || []).length})`}
                  </button>
                  <button type="button" className="btn btn-navy btn-sm" onClick={fetchTaxonomyTree}>↻ Refresh Tree</button>
                </div>
              </div>

              {(taxonomyData.tree || []).length === 0 ? (
                <p style={{ color: '#64748b', margin: '10px 0' }}>Loading folder tree from database...</p>
              ) : (
                <div style={{ maxHeight: '420px', overflowY: 'auto', paddingRight: '4px' }}>
                  {(taxonomyData.tree || []).map((rootNode, rIdx, arr) => renderTaxonomyTreeNode(rootNode, arr, rIdx, 0))}
                </div>
              )}

              {showDeletedTaxNodes && (
                <div style={{ marginTop: '12px', padding: '10px', background: '#fef2f2', borderRadius: '8px' }}>
                  <strong style={{ fontSize: '13px', color: '#991b1b' }}>Deleted Taxonomy Folders ({(taxonomyData.deletedNodes || []).length})</strong>
                  {(taxonomyData.deletedNodes || []).length === 0 ? (
                    <div style={{ fontSize: '12px', color: '#64748b', marginTop: '4px' }}>No deleted folders.</div>
                  ) : (
                    <div style={{ display: 'grid', gap: '6px', marginTop: '8px' }}>
                      {(taxonomyData.deletedNodes || []).map((dn) => (
                        <div key={`del-tn-${dn.id}`} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', background: '#fff', padding: '6px 10px', borderRadius: '6px' }}>
                          <span style={{ fontSize: '12.5px' }}><strong>{dn.name}</strong> <small style={{ color: '#64748b' }}>({dn.fullPath})</small></span>
                          <button type="button" className="btn btn-approve btn-sm" onClick={() => handleRestoreTaxNode(dn.id)}>Restore</button>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              )}
            </div>

            <div className="panel">
              <div className="panel-header">
                <h3>Create Admin Premium Batch / Course</h3>
              </div>
              <form onSubmit={handleCreatePremBatch} style={{ display: 'flex', flexWrap: 'wrap', gap: '10px', alignItems: 'center' }}>
                <input className="input-control" placeholder="Batch Title *" required value={newPremBatch.title} onChange={(e) => setNewPremBatch({ ...newPremBatch, title: e.target.value })} />
                <input className="input-control" placeholder="Subject" value={newPremBatch.subject} onChange={(e) => setNewPremBatch({ ...newPremBatch, subject: e.target.value })} style={{ width: '130px' }} />
                {renderTaxonomySelects(newPremBatch, setNewPremBatch, 'BATCH')}
                <label style={{ display: 'flex', alignItems: 'center', gap: '4px', fontSize: '12.5px', fontWeight: 700, padding: '6px 10px', background: '#ecfdf5', borderRadius: '8px', color: '#065f46' }}>
                  <input
                    type="checkbox"
                    checked={Boolean(newPremBatch.isFree)}
                    onChange={(e) => setNewPremBatch({ ...newPremBatch, isFree: e.target.checked, monthlyFee: e.target.checked ? 0 : (newPremBatch.monthlyFee || 499) })}
                  />
                  Offer FREE (₹0)
                </label>
                {!newPremBatch.isFree && (
                  <input className="input-control" type="number" placeholder="Fee ₹" value={newPremBatch.monthlyFee} onChange={(e) => setNewPremBatch({ ...newPremBatch, monthlyFee: Number(e.target.value) })} style={{ width: '95px' }} />
                )}
                <input className="input-control" type="number" placeholder="MRP ₹ (opt)" value={newPremBatch.originalPrice} onChange={(e) => setNewPremBatch({ ...newPremBatch, originalPrice: e.target.value })} style={{ width: '105px' }} />
                <input className="input-control" placeholder="Schedule / Timing" value={newPremBatch.scheduleText} onChange={(e) => setNewPremBatch({ ...newPremBatch, scheduleText: e.target.value })} style={{ width: '150px' }} />
                <select className="input-control" value={newPremBatch.targetAudience} onChange={(e) => setNewPremBatch({ ...newPremBatch, targetAudience: e.target.value })}>
                  <option value="student">Students Only</option>
                  <option value="teacher">Teachers Only</option>
                  <option value="both">Both (Students & Teachers)</option>
                </select>
                <input className="input-control" type="number" placeholder="Comm %" value={newPremBatch.commissionPercent} onChange={(e) => setNewPremBatch({ ...newPremBatch, commissionPercent: Number(e.target.value) })} style={{ width: '85px' }} />
                <input className="input-control" placeholder="Thumbnail URL (optional)" value={newPremBatch.thumbnailUrl} onChange={(e) => setNewPremBatch({ ...newPremBatch, thumbnailUrl: e.target.value })} style={{ width: '175px' }} />
                <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer' }}>
                  {uploadingThumb ? 'Uploading...' : newPremBatch.thumbnailUrl ? '🖼️ Thumb ✓' : '🖼️ Upload Thumb'}
                  <input type="file" accept="image/*" hidden onChange={(e) => handleUploadThumbnailFile(e.target.files?.[0], (u) => setNewPremBatch((p) => ({ ...p, thumbnailUrl: u })))} />
                </label>
                <button type="submit" className="btn btn-orange">+ Create Premium Batch</button>
              </form>
            </div>

            <div className="panel">
              <div className="panel-header">
                <h3>Create Admin Premium Test Series (With Optional PDF-to-200 AI Questions)</h3>
              </div>
              <form onSubmit={handleCreatePremTest} style={{ display: 'flex', flexWrap: 'wrap', gap: '10px', alignItems: 'center' }}>
                <input className="input-control" placeholder="Test Series Title *" required value={newPremTest.title} onChange={(e) => setNewPremTest({ ...newPremTest, title: e.target.value })} />
                <input className="input-control" placeholder="Subject" value={newPremTest.subject} onChange={(e) => setNewPremTest({ ...newPremTest, subject: e.target.value })} style={{ width: '125px' }} />
                <select className="input-control" value={normalizeTestCategory(newPremTest.testType)} onChange={(e) => setNewPremTest({ ...newPremTest, testType: e.target.value })}>
                  <option value="MOCK_TEST">MOCK TEST</option>
                  <option value="SUBJECT_WISE_TEST">SUBJECT WISE TEST</option>
                  <option value="PYQ_TEST">PYQ TEST</option>
                </select>
                {renderTaxonomySelects(newPremTest, setNewPremTest, 'TEST_SERIES')}
                <label style={{ display: 'flex', alignItems: 'center', gap: '4px', fontSize: '12.5px', fontWeight: 700, padding: '6px 10px', background: '#ecfdf5', borderRadius: '8px', color: '#065f46' }}>
                  <input
                    type="checkbox"
                    checked={Boolean(newPremTest.isFree)}
                    onChange={(e) => setNewPremTest({ ...newPremTest, isFree: e.target.checked, price: e.target.checked ? 0 : (newPremTest.price || 99) })}
                  />
                  Offer FREE (₹0)
                </label>
                {!newPremTest.isFree && (
                  <input className="input-control" type="number" placeholder="Price ₹" value={newPremTest.price} onChange={(e) => setNewPremTest({ ...newPremTest, price: Number(e.target.value), isFree: Number(e.target.value) <= 0 })} style={{ width: '95px' }} />
                )}
                <input className="input-control" type="number" placeholder="MRP ₹ (opt)" value={newPremTest.originalPrice} onChange={(e) => setNewPremTest({ ...newPremTest, originalPrice: e.target.value })} style={{ width: '105px' }} />
                <input className="input-control" type="number" placeholder="Validity (Days)" value={newPremTest.validityDays} onChange={(e) => setNewPremTest({ ...newPremTest, validityDays: Number(e.target.value) })} style={{ width: '110px' }} />
                <input className="input-control" placeholder="Language (e.g. Bilingual)" value={newPremTest.languageLabel} onChange={(e) => setNewPremTest({ ...newPremTest, languageLabel: e.target.value })} style={{ width: '150px' }} />
                <input className="input-control" type="number" placeholder="Comm %" value={newPremTest.commissionPercent} onChange={(e) => setNewPremTest({ ...newPremTest, commissionPercent: Number(e.target.value) })} style={{ width: '85px' }} />
                <select className="input-control" value={newPremTest.targetAudience} onChange={(e) => setNewPremTest({ ...newPremTest, targetAudience: e.target.value })}>
                  <option value="student">Students Only</option>
                  <option value="teacher">Teachers Only</option>
                  <option value="both">Both</option>
                </select>
                <input className="input-control" placeholder="Thumbnail URL (optional)" value={newPremTest.thumbnailUrl} onChange={(e) => setNewPremTest({ ...newPremTest, thumbnailUrl: e.target.value })} style={{ width: '165px' }} />
                <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer' }}>
                  {uploadingThumb ? 'Uploading...' : newPremTest.thumbnailUrl ? '🖼️ Thumb ✓' : '🖼️ Upload Thumb'}
                  <input type="file" accept="image/*" hidden onChange={(e) => handleUploadThumbnailFile(e.target.files?.[0], (u) => setNewPremTest((p) => ({ ...p, thumbnailUrl: u })))} />
                </label>
                <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer' }}>
                  {premTestPdfFile ? `📄 ${premTestPdfFile.name}` : '📄 Attach Question PDF (Up to 200 MCQs)'}
                  <input type="file" accept=".pdf" hidden onChange={(e) => setPremTestPdfFile(e.target.files?.[0] || null)} />
                </label>
                <button type="submit" className="btn btn-navy" disabled={creatingPremTest}>
                  {creatingPremTest ? 'Creating & Extracting...' : '+ Create Test Series'}
                </button>
              </form>
            </div>

            <div className="panel">
              <div className="panel-header">
                <h3>Pending Teacher Promotion Requests</h3>
              </div>
              <div className="table-wrap"><table>
                <thead><tr><th>Type</th><th>Title</th><th>Teacher</th><th>Fee / Price</th><th>Action</th></tr></thead>
                <tbody>
                  {(premiumCatalog.pendingBatches || []).map((b) => (
                    <tr key={`pb-${b.id}`}>
                      <td>Batch</td><td><strong>{b.title}</strong></td><td>{b.teacherName}</td><td>{b.isFree || Number(b.monthlyFee || 0) <= 0 ? 'FREE' : `₹${b.monthlyFee}`}</td>
                      <td>
                        <button className="btn btn-approve btn-sm" onClick={() => openModal('promoteContent', { itemType: 'batch', ...b })}>Approve / Configure</button>
                        <button className="btn btn-reject btn-sm" style={{ marginLeft: '6px' }} onClick={() => handlePromoteContent('batch', b.id, 'Reject', 'student', null)}>Reject</button>
                      </td>
                    </tr>
                  ))}
                  {(premiumCatalog.pendingTests || []).map((t) => (
                    <tr key={`pt-${t.id}`}>
                      <td>Test Series</td><td><strong>{t.title}</strong><br /><small>{t.taxonomyPath || t.categoryName || ''}</small></td><td>{t.teacherName}</td><td>{t.isFree || Number(t.price || 0) <= 0 ? 'FREE' : `₹${t.price}`}</td>
                      <td>
                        <button className="btn btn-approve btn-sm" onClick={() => openModal('promoteContent', { itemType: 'mocktest', ...t })}>Approve / Configure</button>
                        <button className="btn btn-reject btn-sm" style={{ marginLeft: '6px' }} onClick={() => handlePromoteContent('mocktest', t.id, 'Reject', 'student', null)}>Reject</button>
                      </td>
                    </tr>
                  ))}
                  {(premiumCatalog.pendingBatches || []).length === 0 && (premiumCatalog.pendingTests || []).length === 0 && (
                    <tr><td colSpan="5" style={{ textAlign: 'center', color: '#64748b' }}>No pending promotion requests.</td></tr>
                  )}
                </tbody>
              </table></div>
            </div>

            <div className="panel">
              <div className="panel-header"><h3>Active Premium Batches & Teacher Batches (Folders, Free/Paid & Publish Control)</h3></div>
              <div className="table-wrap"><table>
                <thead><tr><th>Title</th><th>Teacher</th><th>Audience</th><th>Fee / Price</th><th>Comm %</th><th>Status</th><th>Action</th></tr></thead>
                <tbody>
                  {[...(premiumCatalog.premiumBatches || []), ...(premiumCatalog.teacherBatches || [])].map((b) => {
                    const isFreeB = b.isFree || Number(b.monthlyFee || 0) <= 0;
                    return (
                    <tr key={b.id}>
                      <td>
                        <strong>{b.title}</strong>
                        <br />
                        <small>{b.taxonomyPath || `${b.categoryName || 'General'}${b.subCategoryName ? ` → ${b.subCategoryName}` : ''}`} • {b.subject} • {(b.folders || []).length} folders</small>
                        {b.thumbnailUrl && <div style={{ fontSize: '11px', color: '#15803d' }}>🖼️ Thumbnail Set</div>}
                      </td>
                      <td>{b.teacherName}</td>
                      <td>{b.targetAudience || 'student'}</td>
                      <td>
                        <span className={`badge ${isFreeB ? 'badge-green' : 'badge-blue'}`}>{isFreeB ? 'FREE' : `₹${b.monthlyFee}`}</span>
                        {b.originalPrice && Number(b.originalPrice) > Number(b.monthlyFee || 0) && (
                          <div style={{ fontSize: '11px', color: '#94a3b8', textDecoration: 'line-through' }}>₹{b.originalPrice}</div>
                        )}
                      </td>
                      <td>{b.commissionPercent != null ? `${b.commissionPercent}%` : 'Global'}</td>
                      <td>
                        <span className={`badge ${b.isPremium ? 'badge-green' : ''}`}>{b.isPremium ? 'PREMIUM ✓' : 'Standard'}</span>
                        {b.isActive === false && <div style={{ fontSize: '11px', color: '#dc2626', fontWeight: 700 }}>Hidden</div>}
                      </td>
                      <td style={{ display: 'flex', gap: '6px', flexWrap: 'wrap' }}>
                        <button className="btn btn-navy btn-sm" onClick={() => { setBatchFolderForm({ id: null, folderName: '', description: '', thumbnailUrl: '', sortOrder: 0 }); setBatchItemForm({ id: null, folderId: null, title: '', itemType: 'Video', youtubeUrl: '', fileUrl: '', durationMinutes: 45, isFreePreview: false, thumbnailUrl: '' }); openModal('manageBatchFolders', b); }}>📁 Folders & Classes</button>
                        <button className="btn btn-outline btn-sm" onClick={() => openModal('editPremItem', { kind: 'batch', ...b, isFree: isFreeB, ...parseTaxonomyToState(b) })}>Edit</button>
                        <button className="btn btn-outline btn-sm" onClick={() => handleTogglePremActive('batch', b.id)}>{b.isActive === false ? 'Publish' : 'Hide'}</button>
                        {!b.isPremium && (
                          <button className="btn btn-orange btn-sm" onClick={() => openModal('promoteContent', { itemType: 'batch', ...b })}>Transfer to Premium</button>
                        )}
                        <button className="btn btn-reject btn-sm" onClick={() => handleDeletePremItem('batch', b.id)}>Delete</button>
                      </td>
                    </tr>
                  );})}
                </tbody>
              </table></div>
            </div>

            <div className="panel">
              <div className="panel-header"><h3>Active Premium Test Series & Teacher Tests (1-Click Transfer + PDF-to-200 Extract)</h3></div>
              <div className="table-wrap"><table>
                <thead><tr><th>Title</th><th>Teacher</th><th>Audience</th><th>Price</th><th>Live Questions</th><th>Status</th><th>Action</th></tr></thead>
                <tbody>
                  {[...(premiumCatalog.premiumTests || []), ...(premiumCatalog.teacherTests || [])].map((t) => {
                    const isFreeT = t.isFree || Number(t.price || 0) <= 0;
                    return (
                    <tr key={`ptbl-${t.id}`}>
                      <td>
                        <strong>{t.title}</strong>
                        <span className="badge badge-blue" style={{ marginLeft: '6px', fontSize: '10px' }}>{formatTestCategory(t.testType)}</span>
                        <br />
                        <small>{t.taxonomyPath || `${t.categoryName || 'General'}${t.subCategoryName ? ` → ${t.subCategoryName}` : ''}`} • {t.subject} • {t.validityDays || 180}d • {t.languageLabel || 'Bilingual'}</small>
                        {t.thumbnailUrl && <div style={{ fontSize: '11px', color: '#15803d' }}>🖼️ Thumbnail Set</div>}
                      </td>
                      <td>{t.teacherName}</td>
                      <td>{t.targetAudience || 'student'}</td>
                      <td>
                        <span className={`badge ${isFreeT ? 'badge-green' : 'badge-blue'}`}>{isFreeT ? 'FREE' : `₹${t.price}`}</span>
                        {t.originalPrice && Number(t.originalPrice) > Number(t.price || 0) && (
                          <div style={{ fontSize: '11px', color: '#94a3b8', textDecoration: 'line-through' }}>₹{t.originalPrice}</div>
                        )}
                      </td>
                      <td>
                        <span className="badge badge-blue">{t.folderCount ?? 0} Folders • {t.testCount ?? 0} Tests</span>
                        <div style={{ fontSize: '11px', color: '#475569', marginTop: '2px' }}>{t.questionCount ?? 0} Standalone MCQs</div>
                        {t.testPdfUrl && <div style={{ fontSize: '11px', color: '#15803d', marginTop: '2px' }}>PDF Attached</div>}
                      </td>
                      <td>
                        <span className={`badge ${t.isPremium ? 'badge-green' : ''}`}>{t.isPremium ? 'PREMIUM ✓' : 'Standard'}</span>
                        {t.isActive === false && <div style={{ fontSize: '11px', color: '#dc2626', fontWeight: 700 }}>Hidden</div>}
                      </td>
                      <td style={{ display: 'flex', gap: '6px', flexWrap: 'wrap' }}>
                        <button className="btn btn-navy btn-sm" onClick={() => { setTsFolderForm({ id: null, folderName: '', description: '', thumbnailUrl: '', sortOrder: 0 }); setTsChildTestForm({ id: null, folderId: null, title: '', subject: t.subject || 'General', testType: 'MOCK_TEST', durationMinutes: 30, totalMarks: 50, isFreePreview: false, thumbnailUrl: '', pdfFile: null }); openModal('manageTestSeriesFolders', t); }}>📁 Folders & Tests</button>
                        <button className="btn btn-outline btn-sm" onClick={() => openModal('editPremItem', { kind: 'mocktest', ...t, isFree: isFreeT, ...parseTaxonomyToState(t) })}>Edit</button>
                        <button className="btn btn-outline btn-sm" onClick={() => handleTogglePremActive('mocktest', t.id)}>{t.isActive === false ? 'Publish' : 'Hide'}</button>
                        {!t.isPremium && (
                          <button className="btn btn-orange btn-sm" onClick={() => openModal('promoteContent', { itemType: 'mocktest', ...t })}>Transfer to Premium</button>
                        )}
                        <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer' }}>
                          {extractingTestId === t.id ? 'Extracting...' : '⚡ Upload PDF -> 200 MCQs'}
                          <input
                            type="file"
                            accept=".pdf"
                            hidden
                            disabled={extractingTestId === t.id}
                            onChange={(e) => {
                              const f = e.target.files?.[0];
                              if (f) handleExtractPdfForTest(t.id, f);
                              e.target.value = '';
                            }}
                          />
                        </label>
                        <button className="btn btn-reject btn-sm" onClick={() => handleDeletePremItem('mocktest', t.id)}>Delete</button>
                      </td>
                    </tr>
                  );})}
                </tbody>
              </table></div>
            </div>

            {((premiumCatalog.deletedBatches || []).length > 0 || (premiumCatalog.deletedTests || []).length > 0) && (
              <div className="panel" style={{ background: '#fff5f5' }}>
                <div className="panel-header"><h3>Deleted Batches & Test Series Archive (1-Click Restore)</h3></div>
                <div style={{ display: 'grid', gap: '8px' }}>
                  {(premiumCatalog.deletedBatches || []).map((db) => (
                    <div key={`db-${db.id}`} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', background: '#fff', padding: '8px 12px', borderRadius: '8px' }}>
                      <span><strong>[Batch]</strong> {db.title} <small>({db.subject})</small></span>
                      <button type="button" className="btn btn-approve btn-sm" onClick={() => handleRestorePremItem('batch', db.id)}>Restore Batch</button>
                    </div>
                  ))}
                  {(premiumCatalog.deletedTests || []).map((dt) => (
                    <div key={`dt-${dt.id}`} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', background: '#fff', padding: '8px 12px', borderRadius: '8px' }}>
                      <span><strong>[Test Series]</strong> {dt.title} <small>({dt.subject})</small></span>
                      <button type="button" className="btn btn-approve btn-sm" onClick={() => handleRestorePremItem('mocktest', dt.id)}>Restore Test Series</button>
                    </div>
                  ))}
                </div>
              </div>
            )}
          </div>
        )}

        {/* MODALS */}
        {activeModal === 'taxNodeModal' && (
          <div className="modal-overlay">
            <div className="modal-box" style={{ maxWidth: '520px', width: '95vw' }}>
              <h3>{taxNodeForm.id ? `Edit Folder: ${taxNodeForm.name}` : 'Create Taxonomy Folder'}</h3>
              <form onSubmit={handleSaveTaxNode} style={{ display: 'grid', gap: '10px', marginTop: '10px' }}>
                <label style={{ fontSize: '12px', fontWeight: 700 }}>
                  Parent Folder
                  <select className="input-control" style={{ marginTop: '4px', width: '100%' }} value={taxNodeForm.parentId} onChange={(e) => setTaxNodeForm({ ...taxNodeForm, parentId: e.target.value })}>
                    <option value="">-- Root Tab (Top Level) --</option>
                    {(taxonomyData.nodes || []).filter((n) => n.id !== taxNodeForm.id).map((n) => (
                      <option key={`p-${n.id}`} value={n.id}>{n.fullPath || n.name}</option>
                    ))}
                  </select>
                </label>
                <input className="input-control" required placeholder="Folder Name *" value={taxNodeForm.name} onChange={(e) => setTaxNodeForm({ ...taxNodeForm, name: e.target.value })} />
                <select className="input-control" value={taxNodeForm.scope} onChange={(e) => setTaxNodeForm({ ...taxNodeForm, scope: e.target.value })}>
                  <option value="BOTH">Scope: Both (Batches & Test Series)</option>
                  <option value="BATCH">Scope: Batches Only</option>
                  <option value="TEST_SERIES">Scope: Test Series Only</option>
                </select>
                <div style={{ display: 'flex', gap: '8px' }}>
                  <input className="input-control" type="number" placeholder="Sort Order" value={taxNodeForm.sortOrder} onChange={(e) => setTaxNodeForm({ ...taxNodeForm, sortOrder: Number(e.target.value) })} style={{ width: '120px' }} />
                  <input className="input-control" placeholder="Accent Hex (e.g. #FF6B00)" value={taxNodeForm.accentColor} onChange={(e) => setTaxNodeForm({ ...taxNodeForm, accentColor: e.target.value })} style={{ flex: 1 }} />
                </div>
                <input className="input-control" placeholder="Folder Thumbnail URL (optional)" value={taxNodeForm.thumbnailUrl} onChange={(e) => setTaxNodeForm({ ...taxNodeForm, thumbnailUrl: e.target.value })} />
                <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer', textAlign: 'center' }}>
                  {uploadingThumb ? 'Uploading Thumbnail...' : '🖼️ Upload Folder Thumbnail'}
                  <input type="file" accept="image/*" hidden onChange={(e) => handleUploadThumbnailFile(e.target.files?.[0], (u) => setTaxNodeForm((f) => ({ ...f, thumbnailUrl: u })))} />
                </label>
                <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '13px' }}>
                  <input type="checkbox" checked={taxNodeForm.isActive !== false} onChange={(e) => setTaxNodeForm({ ...taxNodeForm, isActive: e.target.checked })} />
                  Active (Visible in Student & Teacher Apps)
                </label>
                <div className="modal-actions">
                  <button type="button" className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                  <button type="submit" className="btn btn-approve" disabled={savingTaxNode}>{savingTaxNode ? 'Saving...' : 'Save Folder'}</button>
                </div>
              </form>
            </div>
          </div>
        )}

        {activeModal === 'manageBatchFolders' && (
          <div className="modal-overlay">
            <div className="modal-box" style={{ maxWidth: '900px', width: '95vw', maxHeight: '88vh', overflowY: 'auto' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '10px' }}>
                <div>
                  <h3 style={{ margin: 0 }}>📁 Batch Folders & Classes: {modalData.title}</h3>
                  <small style={{ color: '#64748b' }}>{modalData.taxonomyPath || modalData.categoryName || 'General'}</small>
                </div>
                <button className="btn btn-outline btn-sm" onClick={() => setActiveModal(null)}>✕ Close</button>
              </div>

              <form onSubmit={(e) => handleSaveBatchFolder(modalData.id, e)} style={{ display: 'flex', flexWrap: 'wrap', gap: '8px', padding: '12px', background: '#f8fafc', borderRadius: '10px', marginBottom: '14px' }}>
                <input className="input-control" required placeholder="Subject Folder Name *" value={batchFolderForm.folderName} onChange={(e) => setBatchFolderForm({ ...batchFolderForm, folderName: e.target.value })} style={{ flex: 2, minWidth: '180px' }} />
                <input className="input-control" placeholder="Description (optional)" value={batchFolderForm.description} onChange={(e) => setBatchFolderForm({ ...batchFolderForm, description: e.target.value })} style={{ flex: 2, minWidth: '150px' }} />
                <input className="input-control" placeholder="Thumb URL" value={batchFolderForm.thumbnailUrl} onChange={(e) => setBatchFolderForm({ ...batchFolderForm, thumbnailUrl: e.target.value })} style={{ width: '130px' }} />
                <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer' }}>
                  {uploadingThumb ? '...' : '🖼️ Thumb'}
                  <input type="file" accept="image/*" hidden onChange={(e) => handleUploadThumbnailFile(e.target.files?.[0], (u) => setBatchFolderForm((f) => ({ ...f, thumbnailUrl: u })))} />
                </label>
                <button type="submit" className="btn btn-orange btn-sm" disabled={savingBatchItem}>{batchFolderForm.id ? 'Update Folder' : '+ Add Folder'}</button>
                {batchFolderForm.id && (
                  <button type="button" className="btn btn-outline btn-sm" onClick={() => setBatchFolderForm({ id: null, folderName: '', description: '', thumbnailUrl: '', sortOrder: 0 })}>Cancel Edit</button>
                )}
              </form>

              {(modalData.folders || []).length === 0 ? (
                <p style={{ color: '#64748b', textAlign: 'center', padding: '16px' }}>No subject folders inside this batch yet. Add one above!</p>
              ) : (modalData.folders || []).map((f, fIdx, fArr) => (
                <div key={f.id} style={{ border: '1px solid #e2e8f0', borderRadius: '10px', padding: '12px', marginBottom: '12px' }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '8px' }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                      {f.thumbnailUrl && <img src={resolveMediaUrl(f.thumbnailUrl)} alt="" style={{ width: '48px', height: '27px', borderRadius: '6px', objectFit: 'cover' }} />}
                      <div>
                        <strong>📁 {f.folderName}</strong> <span className="badge badge-blue">{(f.items || []).length} Classes/Items</span>
                        {f.description && <div style={{ fontSize: '12px', color: '#64748b' }}>{f.description}</div>}
                      </div>
                    </div>
                    <div style={{ display: 'flex', gap: '6px', flexWrap: 'wrap' }}>
                      <button type="button" className="btn btn-outline btn-sm" disabled={fIdx === 0} onClick={() => handleMoveBatchFolder(modalData.id, fArr, fIdx, -1)}>↑</button>
                      <button type="button" className="btn btn-outline btn-sm" disabled={fIdx === fArr.length - 1} onClick={() => handleMoveBatchFolder(modalData.id, fArr, fIdx, 1)}>↓</button>
                      <button type="button" className="btn btn-outline btn-sm" onClick={() => setBatchFolderForm({ id: f.id, folderName: f.folderName, description: f.description || '', thumbnailUrl: f.thumbnailUrl || '', sortOrder: f.sortOrder || 0 })}>Edit Folder</button>
                      <button
                        type="button"
                        className="btn btn-navy btn-sm"
                        onClick={() => setBatchItemForm({ id: null, folderId: f.id, title: '', itemType: 'Video', youtubeUrl: '', fileUrl: '', durationMinutes: 45, isFreePreview: false, thumbnailUrl: '' })}
                      >
                        + Add Class / PDF
                      </button>
                      <button type="button" className="btn btn-reject btn-sm" onClick={() => handleDeleteBatchFolder(modalData.id, f.id)}>Delete Folder</button>
                    </div>
                  </div>

                  {batchItemForm.folderId === f.id && (
                    <form onSubmit={(e) => handleSaveBatchItem(modalData.id, e)} style={{ display: 'flex', flexWrap: 'wrap', gap: '8px', marginTop: '10px', padding: '10px', background: '#fff7ed', borderRadius: '8px' }}>
                      <input className="input-control" required placeholder="Lecture / Material Title *" value={batchItemForm.title} onChange={(e) => setBatchItemForm({ ...batchItemForm, title: e.target.value })} />
                      <select className="input-control" value={batchItemForm.itemType} onChange={(e) => setBatchItemForm({ ...batchItemForm, itemType: e.target.value })}>
                        <option value="Video">Video Lecture</option>
                        <option value="PDF">Notes / PDF</option>
                        <option value="MockTest">Test Link</option>
                      </select>
                      <input className="input-control" placeholder="YouTube URL (optional)" value={batchItemForm.youtubeUrl} onChange={(e) => setBatchItemForm({ ...batchItemForm, youtubeUrl: e.target.value })} style={{ minWidth: '170px' }} />
                      <input className="input-control" placeholder="File / PDF URL (optional)" value={batchItemForm.fileUrl} onChange={(e) => setBatchItemForm({ ...batchItemForm, fileUrl: e.target.value })} style={{ minWidth: '150px' }} />
                      <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer' }}>
                        📄 Upload PDF/File
                        <input type="file" hidden onChange={(e) => handleUploadThumbnailFile(e.target.files?.[0], (u) => setBatchItemForm((it) => ({ ...it, fileUrl: u })))} />
                      </label>
                      <input className="input-control" type="number" placeholder="Mins" value={batchItemForm.durationMinutes} onChange={(e) => setBatchItemForm({ ...batchItemForm, durationMinutes: Number(e.target.value) })} style={{ width: '75px' }} />
                      <input className="input-control" placeholder="Thumb URL" value={batchItemForm.thumbnailUrl} onChange={(e) => setBatchItemForm({ ...batchItemForm, thumbnailUrl: e.target.value })} style={{ width: '130px' }} />
                      <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer' }}>
                        🖼️ Thumb
                        <input type="file" accept="image/*" hidden onChange={(e) => handleUploadThumbnailFile(e.target.files?.[0], (u) => setBatchItemForm((it) => ({ ...it, thumbnailUrl: u })))} />
                      </label>
                      <label style={{ display: 'flex', alignItems: 'center', gap: '4px', fontSize: '12px', fontWeight: 700 }}>
                        <input type="checkbox" checked={Boolean(batchItemForm.isFreePreview)} onChange={(e) => setBatchItemForm({ ...batchItemForm, isFreePreview: e.target.checked })} />
                        Free Preview
                      </label>
                      <button type="submit" className="btn btn-approve btn-sm" disabled={savingBatchItem}>{savingBatchItem ? 'Saving...' : (batchItemForm.id ? 'Update Item' : 'Save Item')}</button>
                      <button type="button" className="btn btn-outline btn-sm" onClick={() => setBatchItemForm({ id: null, folderId: null, title: '', itemType: 'Video', youtubeUrl: '', fileUrl: '', durationMinutes: 45, isFreePreview: false, thumbnailUrl: '' })}>Cancel</button>
                    </form>
                  )}

                  {(f.items || []).length > 0 && (
                    <div style={{ marginTop: '8px', display: 'grid', gap: '6px' }}>
                      {(f.items || []).map((it) => (
                        <div key={it.id} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', padding: '6px 10px', background: '#f8fafc', borderRadius: '8px', fontSize: '12.5px', flexWrap: 'wrap', gap: '6px' }}>
                          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                            {it.thumbnailUrl && <img src={resolveMediaUrl(it.thumbnailUrl)} alt="" style={{ width: '44px', height: '25px', borderRadius: '5px', objectFit: 'cover' }} />}
                            <div>
                              <strong>{it.itemType === 'PDF' ? '📄' : '🎬'} {it.title}</strong> • {it.itemType} • {it.durationMinutes || 45}m
                              {it.isFreePreview ? <span className="badge badge-green" style={{ marginLeft: '6px' }}>Free Preview</span> : <span className="badge" style={{ marginLeft: '6px' }}>Paid Locked</span>}
                            </div>
                          </div>
                          <div style={{ display: 'flex', gap: '6px' }}>
                            <button
                              type="button"
                              className="btn btn-outline btn-sm"
                              onClick={() => setBatchItemForm({
                                id: it.id,
                                folderId: f.id,
                                title: it.title || '',
                                itemType: it.itemType || 'Video',
                                youtubeUrl: it.youtubeUrl || '',
                                fileUrl: it.fileUrl || '',
                                durationMinutes: it.durationMinutes || 45,
                                isFreePreview: Boolean(it.isFreePreview),
                                thumbnailUrl: it.thumbnailUrl || '',
                              })}
                            >
                              Edit
                            </button>
                            <button type="button" className="btn btn-reject btn-sm" onClick={() => handleDeleteBatchItem(modalData.id, it.id)}>Delete</button>
                          </div>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              ))}
            </div>
          </div>
        )}

        {activeModal === 'editPremItem' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Edit {modalData.kind === 'batch' ? 'Premium Batch' : 'Test Series'}: {modalData.title}</h3>
              <div style={{ display: 'grid', gap: '10px', marginTop: '10px' }}>
                <input className="input-control" placeholder="Title" value={modalData.title || ''} onChange={(e) => setModalData({ ...modalData, title: e.target.value })} />
                <input className="input-control" placeholder="Subject" value={modalData.subject || ''} onChange={(e) => setModalData({ ...modalData, subject: e.target.value })} />
                {renderTaxonomySelects(modalData, setModalData, modalData.kind === 'batch' ? 'BATCH' : 'TEST_SERIES')}
                <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '13px', fontWeight: 700, color: '#065f46' }}>
                  <input
                    type="checkbox"
                    checked={Boolean(modalData.isFree)}
                    onChange={(e) => setModalData(modalData.kind === 'batch'
                      ? { ...modalData, isFree: e.target.checked, monthlyFee: e.target.checked ? 0 : (modalData.monthlyFee || 499) }
                      : { ...modalData, isFree: e.target.checked, price: e.target.checked ? 0 : (modalData.price || 99) })}
                  />
                  Offer for FREE (₹0)
                </label>
                {!modalData.isFree && (
                  <input
                    className="input-control"
                    type="number"
                    placeholder={modalData.kind === 'batch' ? 'Fee ₹' : 'Price ₹'}
                    value={modalData.kind === 'batch' ? (modalData.monthlyFee ?? 0) : (modalData.price ?? 0)}
                    onChange={(e) => setModalData(modalData.kind === 'batch' ? { ...modalData, monthlyFee: Number(e.target.value) } : { ...modalData, price: Number(e.target.value), isFree: Number(e.target.value) <= 0 })}
                  />
                )}
                <input
                  className="input-control"
                  type="number"
                  placeholder="Original Price / MRP ₹ (optional)"
                  value={modalData.originalPrice ?? ''}
                  onChange={(e) => setModalData({ ...modalData, originalPrice: e.target.value ? Number(e.target.value) : null })}
                />
                {modalData.kind === 'mocktest' && (
                  <>
                    <select className="input-control" value={normalizeTestCategory(modalData.testType)} onChange={(e) => setModalData({ ...modalData, testType: e.target.value })}>
                      <option value="MOCK_TEST">MOCK TEST</option>
                      <option value="SUBJECT_WISE_TEST">SUBJECT WISE TEST</option>
                      <option value="PYQ_TEST">PYQ TEST</option>
                    </select>
                    <input className="input-control" type="number" placeholder="Validity (Days)" value={modalData.validityDays ?? 180} onChange={(e) => setModalData({ ...modalData, validityDays: Number(e.target.value) })} />
                    <input className="input-control" placeholder="Language (e.g. Bilingual EN/HI)" value={modalData.languageLabel || ''} onChange={(e) => setModalData({ ...modalData, languageLabel: e.target.value })} />
                  </>
                )}
                <select className="input-control" value={modalData.targetAudience || 'student'} onChange={(e) => setModalData({ ...modalData, targetAudience: e.target.value })}>
                  <option value="student">Students Only</option>
                  <option value="teacher">Teachers Only</option>
                  <option value="both">Both (Students & Teachers)</option>
                </select>
                <label style={{ display: 'flex', alignItems: 'center', gap: '6px', fontSize: '13px' }}>
                  <input type="checkbox" checked={modalData.isActive !== false} onChange={(e) => setModalData({ ...modalData, isActive: e.target.checked })} />
                  Active / Published in Apps
                </label>
                <input className="input-control" placeholder="Thumbnail URL" value={modalData.thumbnailUrl || ''} onChange={(e) => setModalData({ ...modalData, thumbnailUrl: e.target.value })} />
                <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer', textAlign: 'center' }}>
                  {uploadingThumb ? 'Uploading Thumbnail...' : '🖼️ Upload Custom Thumbnail Image'}
                  <input type="file" accept="image/*" hidden onChange={(e) => handleUploadThumbnailFile(e.target.files?.[0], (u) => setModalData((m) => ({ ...m, thumbnailUrl: u })))} />
                </label>
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-approve" onClick={() => handleSavePremEdit(modalData.kind, modalData.id, {
                  title: modalData.title,
                  subject: modalData.subject,
                  classGrade: modalData.classGrade || modalData.subCategoryName || 'All',
                  categoryName: modalData.categoryName,
                  subCategoryName: modalData.subCategoryName,
                  taxonomyPath: modalData.taxonomyPath,
                  monthlyFee: modalData.isFree ? 0 : (modalData.monthlyFee ?? 0),
                  scheduleText: modalData.scheduleText || 'Recorded + Live',
                  durationMinutes: modalData.durationMinutes || 30,
                  totalMarks: modalData.totalMarks || 50,
                  testType: normalizeTestCategory(modalData.testType),
                  validityDays: modalData.validityDays || 180,
                  languageLabel: modalData.languageLabel || 'Bilingual (EN/HI)',
                  price: modalData.isFree ? 0 : (modalData.price ?? 0),
                  originalPrice: modalData.originalPrice ?? null,
                  isFree: Boolean(modalData.isFree || (modalData.kind === 'batch' ? (modalData.monthlyFee ?? 0) <= 0 : (modalData.price ?? 0) <= 0)),
                  isActive: modalData.isActive !== false,
                  thumbnailUrl: modalData.thumbnailUrl || '',
                  targetAudience: modalData.targetAudience || 'student',
                  commissionPercent: modalData.commissionPercent ?? null,
                })}>Save Changes</button>
              </div>
            </div>
          </div>
        )}

        {activeModal === 'manageTestSeriesFolders' && (
          <div className="modal-overlay">
            <div className="modal-box" style={{ maxWidth: '860px', width: '95vw', maxHeight: '88vh', overflowY: 'auto' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '10px' }}>
                <div>
                  <h3 style={{ margin: 0 }}>📁 Test Series Folders: {modalData.title}</h3>
                  <small style={{ color: '#64748b' }}>{modalData.taxonomyPath || modalData.categoryName || 'General'}</small>
                </div>
                <button className="btn btn-outline btn-sm" onClick={() => setActiveModal(null)}>✕ Close</button>
              </div>

              <form onSubmit={(e) => handleCreateTsFolder(modalData.id, e)} style={{ display: 'flex', flexWrap: 'wrap', gap: '8px', padding: '12px', background: '#f8fafc', borderRadius: '10px', marginBottom: '14px' }}>
                <input className="input-control" required placeholder="New Folder Name (e.g., Full Length Mocks / Physics)" value={tsFolderForm.folderName} onChange={(e) => setTsFolderForm({ ...tsFolderForm, folderName: e.target.value })} style={{ flex: 2, minWidth: '180px' }} />
                <input className="input-control" placeholder="Description (optional)" value={tsFolderForm.description} onChange={(e) => setTsFolderForm({ ...tsFolderForm, description: e.target.value })} style={{ flex: 2, minWidth: '150px' }} />
                <input className="input-control" placeholder="Thumb URL" value={tsFolderForm.thumbnailUrl} onChange={(e) => setTsFolderForm({ ...tsFolderForm, thumbnailUrl: e.target.value })} style={{ width: '130px' }} />
                <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer' }}>
                  {uploadingThumb ? '...' : '🖼️ Thumb'}
                  <input type="file" accept="image/*" hidden onChange={(e) => handleUploadThumbnailFile(e.target.files?.[0], (u) => setTsFolderForm((f) => ({ ...f, thumbnailUrl: u })))} />
                </label>
                <button type="submit" className="btn btn-orange btn-sm" disabled={savingTsItem}>{tsFolderForm.id ? 'Update Folder' : '+ Add Folder'}</button>
                {tsFolderForm.id && (
                  <button type="button" className="btn btn-outline btn-sm" onClick={() => setTsFolderForm({ id: null, folderName: '', description: '', thumbnailUrl: '', sortOrder: 0 })}>Cancel Edit</button>
                )}
              </form>

              {(modalData.folders || []).length === 0 ? (
                <p style={{ color: '#64748b', textAlign: 'center', padding: '16px' }}>No folders inside this Test Series yet. Add one above!</p>
              ) : (modalData.folders || []).map((f, fIdx, fArr) => (
                <div key={f.id} style={{ border: '1px solid #e2e8f0', borderRadius: '10px', padding: '12px', marginBottom: '12px' }}>
                  <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', flexWrap: 'wrap', gap: '8px' }}>
                    <div style={{ display: 'flex', alignItems: 'center', gap: '10px' }}>
                      {f.thumbnailUrl && <img src={resolveMediaUrl(f.thumbnailUrl)} alt="" style={{ width: '48px', height: '27px', borderRadius: '6px', objectFit: 'cover' }} />}
                      <div>
                        <strong>📁 {f.folderName}</strong> <span className="badge badge-blue">{(f.tests || []).length} Tests</span>
                        {f.description && <div style={{ fontSize: '12px', color: '#64748b' }}>{f.description}</div>}
                      </div>
                    </div>
                    <div style={{ display: 'flex', gap: '6px', flexWrap: 'wrap' }}>
                      <button type="button" className="btn btn-outline btn-sm" disabled={fIdx === 0} onClick={() => handleMoveTsFolder(modalData.id, fArr, fIdx, -1)}>↑</button>
                      <button type="button" className="btn btn-outline btn-sm" disabled={fIdx === fArr.length - 1} onClick={() => handleMoveTsFolder(modalData.id, fArr, fIdx, 1)}>↓</button>
                      <button type="button" className="btn btn-outline btn-sm" onClick={() => setTsFolderForm({ id: f.id, folderName: f.folderName, description: f.description || '', thumbnailUrl: f.thumbnailUrl || '', sortOrder: f.sortOrder || 0 })}>Edit Folder</button>
                      <button
                        type="button"
                        className="btn btn-navy btn-sm"
                        onClick={() => setTsChildTestForm({ id: null, folderId: f.id, title: '', subject: modalData.subject || 'General', testType: 'MOCK_TEST', durationMinutes: 30, totalMarks: 50, isFreePreview: false, thumbnailUrl: '', pdfFile: null })}
                      >
                        + Add Test in Folder
                      </button>
                      <button type="button" className="btn btn-reject btn-sm" onClick={() => handleDeleteTsFolder(modalData.id, f.id)}>Delete Folder</button>
                    </div>
                  </div>

                  {tsChildTestForm.folderId === f.id && (
                    <form onSubmit={(e) => handleAddChildTestInFolder(modalData, e)} style={{ display: 'flex', flexWrap: 'wrap', gap: '8px', marginTop: '10px', padding: '10px', background: '#fff7ed', borderRadius: '8px' }}>
                      <input className="input-control" required placeholder="Test Name *" value={tsChildTestForm.title} onChange={(e) => setTsChildTestForm({ ...tsChildTestForm, title: e.target.value })} />
                      <input className="input-control" placeholder="Subject" value={tsChildTestForm.subject} onChange={(e) => setTsChildTestForm({ ...tsChildTestForm, subject: e.target.value })} style={{ width: '120px' }} />
                      <select className="input-control" value={normalizeTestCategory(tsChildTestForm.testType)} onChange={(e) => setTsChildTestForm({ ...tsChildTestForm, testType: e.target.value })}>
                        <option value="MOCK_TEST">MOCK TEST</option>
                        <option value="SUBJECT_WISE_TEST">SUBJECT WISE TEST</option>
                        <option value="PYQ_TEST">PYQ TEST</option>
                      </select>
                      <input className="input-control" type="number" placeholder="Mins" value={tsChildTestForm.durationMinutes} onChange={(e) => setTsChildTestForm({ ...tsChildTestForm, durationMinutes: Number(e.target.value) })} style={{ width: '75px' }} />
                      <input className="input-control" type="number" placeholder="Marks" value={tsChildTestForm.totalMarks} onChange={(e) => setTsChildTestForm({ ...tsChildTestForm, totalMarks: Number(e.target.value) })} style={{ width: '80px' }} />
                      <input className="input-control" placeholder="Thumb URL" value={tsChildTestForm.thumbnailUrl} onChange={(e) => setTsChildTestForm({ ...tsChildTestForm, thumbnailUrl: e.target.value })} style={{ width: '130px' }} />
                      <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer' }}>
                        {uploadingThumb ? '...' : '🖼️ Thumb'}
                        <input type="file" accept="image/*" hidden onChange={(e) => handleUploadThumbnailFile(e.target.files?.[0], (u) => setTsChildTestForm((it) => ({ ...it, thumbnailUrl: u })))} />
                      </label>
                      <label style={{ display: 'flex', alignItems: 'center', gap: '4px', fontSize: '12px' }}>
                        <input type="checkbox" checked={tsChildTestForm.isFreePreview} onChange={(e) => setTsChildTestForm({ ...tsChildTestForm, isFreePreview: e.target.checked })} />
                        Free Preview
                      </label>
                      <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer' }}>
                        {tsChildTestForm.pdfFile ? `📄 ${tsChildTestForm.pdfFile.name}` : '📄 PDF (AI 200 MCQs)'}
                        <input type="file" accept=".pdf" hidden onChange={(e) => setTsChildTestForm({ ...tsChildTestForm, pdfFile: e.target.files?.[0] || null })} />
                      </label>
                      <button type="submit" className="btn btn-approve btn-sm" disabled={savingTsItem}>{savingTsItem ? 'Saving...' : (tsChildTestForm.id ? 'Update Test' : 'Save Test')}</button>
                      <button type="button" className="btn btn-outline btn-sm" onClick={() => setTsChildTestForm({ id: null, folderId: null, title: '', subject: modalData.subject || 'General', testType: 'MOCK_TEST', durationMinutes: 30, totalMarks: 50, isFreePreview: false, thumbnailUrl: '', pdfFile: null })}>Cancel</button>
                    </form>
                  )}

                  {(f.tests || []).length > 0 && (
                    <div style={{ marginTop: '8px', display: 'grid', gap: '6px' }}>
                      {(f.tests || []).map((ct) => (
                        <div key={ct.id} style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', padding: '6px 10px', background: '#f8fafc', borderRadius: '8px', fontSize: '12.5px', flexWrap: 'wrap', gap: '6px' }}>
                          <div style={{ display: 'flex', alignItems: 'center', gap: '8px' }}>
                            {ct.thumbnailUrl && <img src={resolveMediaUrl(ct.thumbnailUrl)} alt="" style={{ width: '44px', height: '25px', borderRadius: '5px', objectFit: 'cover' }} />}
                            <div>
                              <strong>📝 {ct.title}</strong> • {ct.durationMinutes}m • {ct.questionCount ?? 0} MCQs
                              <span className="badge badge-blue" style={{ marginLeft: '6px', fontSize: '10px' }}>{formatTestCategory(ct.testType)}</span>
                              {ct.isFree || modalData.isFree ? (
                                <span className="badge badge-green" style={{ marginLeft: '6px' }}>FREE</span>
                              ) : ct.isFreePreview ? (
                                <span className="badge badge-green" style={{ marginLeft: '6px' }}>Free Preview</span>
                              ) : (
                                <span className="badge" style={{ marginLeft: '6px' }}>Paid</span>
                              )}
                            </div>
                          </div>
                          <div style={{ display: 'flex', gap: '6px', flexWrap: 'wrap' }}>
                            <button
                              type="button"
                              className="btn btn-outline btn-sm"
                              onClick={() => setTsChildTestForm({
                                id: ct.id,
                                folderId: f.id,
                                title: ct.title || '',
                                subject: ct.subject || modalData.subject || 'General',
                                testType: normalizeTestCategory(ct.testType),
                                durationMinutes: ct.durationMinutes || 30,
                                totalMarks: ct.totalMarks || 50,
                                isFreePreview: Boolean(ct.isFreePreview),
                                thumbnailUrl: ct.thumbnailUrl || '',
                                pdfFile: null,
                              })}
                            >
                              Edit
                            </button>
                            <label className="btn btn-outline btn-sm" style={{ cursor: 'pointer' }}>
                              {extractingTestId === ct.id ? 'Extracting...' : '⚡ Upload PDF -> 200 MCQs'}
                              <input
                                type="file"
                                accept=".pdf"
                                hidden
                                disabled={extractingTestId === ct.id}
                                onChange={(e) => {
                                  const file = e.target.files?.[0];
                                  if (file) handleExtractPdfForTest(ct.id, file);
                                  e.target.value = '';
                                }}
                              />
                            </label>
                            <button type="button" className="btn btn-reject btn-sm" onClick={() => handleDeleteChildTestInFolder(modalData.id, ct.id)}>Delete</button>
                          </div>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              ))}
            </div>
          </div>
        )}

        {activeModal === 'promoteContent' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Promote to Premium: {modalData.title}</h3>
              <div style={{ display: 'grid', gap: '10px', marginTop: '10px' }}>
                <select id="promAud" className="input-control" defaultValue={modalData.targetAudience || 'student'}>
                  <option value="student">Students Only</option>
                  <option value="teacher">Teachers Only</option>
                  <option value="both">Both (Students & Teachers)</option>
                </select>
                <input id="promComm" className="input-control" type="number" placeholder="Custom Commission % (leave blank for global)" defaultValue={modalData.commissionPercent ?? ''} />
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-approve" onClick={() => handlePromoteContent(modalData.itemType, modalData.id, 'Approve', document.getElementById('promAud').value, document.getElementById('promComm').value)}>Confirm Promote</button>
              </div>
            </div>
          </div>
        )}

        {activeModal === 'markPayoutPaid' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Mark Teacher Payout Paid: {modalData.teacherName}</h3>
              <p style={{ fontSize: '13px', color: '#64748b' }}>Net Amount: <strong>₹{Number(modalData.netAmount || 0).toFixed(2)}</strong> • UPI: <code>{modalData.teacherUpiId || '-'}</code></p>
              <input id="payoutUtrInput" className="input-control" placeholder="Enter Bank / UPI Payout UTR *" style={{ marginTop: '8px' }} />
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-approve" onClick={() => handleMarkPayoutPaid(modalData.id, document.getElementById('payoutUtrInput').value)}>Confirm Paid</button>
              </div>
            </div>
          </div>
        )}
        {activeModal === 'assignAiPlan' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Assign AI Studio Plan: {modalData.fullName}</h3>
              <p style={{ fontSize: '12px', color: '#64748b', marginTop: '4px' }}>
                Current: <strong>{modalData.planName || 'None'}</strong> ({modalData.usedQuota || 0}/{modalData.totalQuota || 0} credits)
              </p>
              {(aiStudioData.plans || []).length === 0 ? (
                <p style={{ color: '#dc2626', fontSize: '13px', marginTop: '10px' }}>
                  No AI Studio plans configured yet. Create a plan under "Manage AI Studio Plans" first.
                </p>
              ) : (
                <div style={{ display: 'grid', gap: '10px', marginTop: '10px' }}>
                  <select id="assignAiPlanSelect" className="input-control" defaultValue={(aiStudioData.plans || [])[0]?.id || ''}>
                    {(aiStudioData.plans || []).map((p) => (
                      <option key={p.id} value={p.id}>
                        {p.name} — ₹{p.priceInr} • {p.credits} credits • {p.validityDays}d {p.isFreeTrial ? '(Free Trial)' : ''} {p.isActive ? '' : '(Inactive)'}
                      </option>
                    ))}
                  </select>
                  <label style={{ fontSize: '12.5px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                    <input id="assignAiReplace" type="checkbox" />
                    Replace existing total quota (unchecked = add credits to current quota)
                  </label>
                  <label style={{ fontSize: '12.5px', display: 'flex', alignItems: 'center', gap: '8px' }}>
                    <input id="assignAiReset" type="checkbox" />
                    Reset Used Quota to 0
                  </label>
                </div>
              )}
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                {(aiStudioData.plans || []).length > 0 && (
                  <button
                    className="btn btn-green"
                    onClick={() => handleAssignAiPlan(
                      modalData.teacherUserId,
                      document.getElementById('assignAiPlanSelect').value,
                      document.getElementById('assignAiReset').checked,
                      document.getElementById('assignAiReplace').checked,
                    )}
                  >
                    Assign &amp; Activate Plan
                  </button>
                )}
              </div>
            </div>
          </div>
        )}
        {activeModal === 'editAiSub' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Edit AI Quota: {modalData.fullName}</h3>
              <div style={{ display: 'grid', gap: '10px', marginTop: '10px' }}>
                <label style={{ fontSize: '12px', fontWeight: 600 }}>
                  <input id="aiSubEnabled" type="checkbox" defaultChecked={modalData.isEnabled} /> Enable AI Studio Access
                </label>
                <input id="aiSubPlan" className="input-control" placeholder="Plan Name" defaultValue={modalData.planName === 'None' ? 'Starter' : modalData.planName} />
                <input id="aiSubQuota" className="input-control" type="number" placeholder="Total Quota" defaultValue={modalData.totalQuota || 25} />
                <input id="aiSubMaxItems" className="input-control" type="number" placeholder="Max Items Per Job" defaultValue={modalData.maxItemsPerJob || 30} />
                <input id="aiSubExpiry" className="input-control" type="date" defaultValue={modalData.expiresAt ? String(modalData.expiresAt).split('T')[0] : ''} />
                <label style={{ fontSize: '12px' }}><input id="aiSubReset" type="checkbox" /> Reset Used Quota to 0</label>
                <label style={{ fontSize: '12px' }}><input id="aiSubPdf" type="checkbox" defaultChecked={modalData.canExportPdf !== false} /> Can Export PDF</label>
                <label style={{ fontSize: '12px' }}><input id="aiSubImg" type="checkbox" defaultChecked={modalData.canExportImages !== false} /> Can Export Images</label>
                <label style={{ fontSize: '12px' }}><input id="aiSubApp" type="checkbox" defaultChecked={modalData.canPublishApp !== false} /> Can Publish to Student App</label>
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-orange" onClick={() => {
                  const expVal = document.getElementById('aiSubExpiry').value;
                  handleSaveAiSubscription(modalData.teacherUserId, {
                    isEnabled: document.getElementById('aiSubEnabled').checked,
                    planName: document.getElementById('aiSubPlan').value,
                    totalQuota: parseInt(document.getElementById('aiSubQuota').value || '0', 10),
                    resetUsedQuota: document.getElementById('aiSubReset').checked,
                    maxItemsPerJob: parseInt(document.getElementById('aiSubMaxItems').value || '30', 10),
                    expiresAt: expVal ? `${expVal}T23:59:59Z` : null,
                    canExportPdf: document.getElementById('aiSubPdf').checked,
                    canExportImages: document.getElementById('aiSubImg').checked,
                    canPublishApp: document.getElementById('aiSubApp').checked,
                  });
                }}>Save Subscription</button>
              </div>
            </div>
          </div>
        )}

        {activeModal === 'upsertAiPlan' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>{modalData.id ? `Edit AI Plan: ${modalData.name}` : 'Create AI Studio Plan'}</h3>
              <div style={{ display: 'grid', gap: '10px', marginTop: '10px' }}>
                <input id="aiPlanName" className="input-control" placeholder="Plan Name (e.g., Starter)" defaultValue={modalData.name || ''} />
                <input id="aiPlanPrice" className="input-control" type="number" placeholder="Price (₹)" defaultValue={modalData.priceInr ?? 199} />
                <input id="aiPlanCredits" className="input-control" type="number" placeholder="Credits" defaultValue={modalData.credits ?? 25} />
                <input id="aiPlanDays" className="input-control" type="number" placeholder="Validity (Days)" defaultValue={modalData.validityDays ?? 30} />
                <input id="aiPlanOrder" className="input-control" type="number" placeholder="Sort Order" defaultValue={modalData.sortOrder ?? 10} />
                <label style={{ display: 'flex', alignItems: 'center', gap: '8px', fontSize: '13px' }}>
                  <input id="aiPlanTrial" type="checkbox" defaultChecked={!!modalData.isFreeTrial} />
                  Is Free Trial Plan (1-click teacher self-activation)
                </label>
                <label style={{ display: 'flex', alignItems: 'center', gap: '8px', fontSize: '13px' }}>
                  <input id="aiPlanActive" type="checkbox" defaultChecked={modalData.isActive !== false} />
                  Active (visible to teachers)
                </label>
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-green" onClick={() => {
                  handleSaveAiPlan(modalData.id, {
                    name: document.getElementById('aiPlanName').value,
                    priceInr: parseFloat(document.getElementById('aiPlanPrice').value || '0'),
                    credits: parseInt(document.getElementById('aiPlanCredits').value || '25', 10),
                    validityDays: parseInt(document.getElementById('aiPlanDays').value || '30', 10),
                    sortOrder: parseInt(document.getElementById('aiPlanOrder').value || '0', 10),
                    isFreeTrial: document.getElementById('aiPlanTrial').checked,
                    isActive: document.getElementById('aiPlanActive').checked,
                  });
                }}>Save Plan</button>
              </div>
            </div>
          </div>
        )}
        {activeModal === 'resolveAiRequest' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Approve AI Studio Request: {modalData.teacherName}</h3>
              <p style={{ fontSize: '12.5px', color: '#475569', marginTop: '4px' }}>
                Plan: <strong>{modalData.requestedPlan}</strong> • Amount: <strong>₹{modalData.amountPaid || 0}</strong> • UTR: <strong>{modalData.paymentUtr || '-'}</strong>
              </p>
              {modalData.screenshotUrl && (
                <div style={{ marginBottom: '8px' }}>
                  <a href={resolveUploadUrl(modalData.screenshotUrl)} target="_blank" rel="noreferrer" className="btn btn-outline btn-sm">Open Payment Screenshot ↗</a>
                </div>
              )}
              <div style={{ display: 'grid', gap: '10px', marginTop: '10px' }}>
                <input id="aiReqPlan" className="input-control" placeholder="Plan Name" defaultValue={modalData.requestedPlan || 'Starter'} />
                <input id="aiReqQuota" className="input-control" type="number" placeholder="Credits to Add" defaultValue={modalData.requestedQuota || 25} />
                <input id="aiReqDays" className="input-control" type="number" placeholder="Valid Days" defaultValue={30} />
                <input id="aiReqNote" className="input-control" placeholder="Admin Note" defaultValue="Approved by Admin" />
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-green" onClick={() => {
                  handleResolveAiRequest(
                    modalData.id,
                    'Approved',
                    parseInt(document.getElementById('aiReqQuota').value || '25', 10),
                    parseInt(document.getElementById('aiReqDays').value || '30', 10),
                    document.getElementById('aiReqPlan').value,
                    document.getElementById('aiReqNote').value,
                  );
                }}>Confirm & Activate</button>
              </div>
            </div>
          </div>
        )}
        {activeModal === 'verifyBadges' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>4-Level Trust Badges: {modalData.fullName}</h3>
              <div className="modal-form">
                <label><input type="checkbox" checked={!!modalData.mobileVerified} onChange={(e) => setModalData({ ...modalData, mobileVerified: e.target.checked })} /> Mobile Verified</label>
                <label><input type="checkbox" checked={!!modalData.idVerified} onChange={(e) => setModalData({ ...modalData, idVerified: e.target.checked })} /> Government ID Verified</label>
                <label><input type="checkbox" checked={!!modalData.qualificationVerified} onChange={(e) => setModalData({ ...modalData, qualificationVerified: e.target.checked })} /> Qualification Certificate Verified</label>
                <label><input type="checkbox" checked={!!modalData.backgroundVerified} onChange={(e) => setModalData({ ...modalData, backgroundVerified: e.target.checked })} /> Background Check Verified</label>
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-approve" onClick={() => handleVerifyBadges(modalData.id, {
                  mobileVerified: !!modalData.mobileVerified,
                  idVerified: !!modalData.idVerified,
                  qualificationVerified: !!modalData.qualificationVerified,
                  backgroundVerified: !!modalData.backgroundVerified,
                })}>Save Verification Badges</button>
              </div>
            </div>
          </div>
        )}
        {activeModal === 'assign' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Assign Verified Tutor to Requirement #{modalData.id}</h3>
              <p style={{ fontSize: '13px', color: '#5a657d', marginBottom: '12px' }}>
                Student: <strong>{modalData.studentName}</strong> • Subject: {modalData.subject} ({modalData.classGrade})
              </p>
              <div className="modal-form">
                <label style={{ fontSize: '12px', fontWeight: 600 }}>Select Verified Tutor:</label>
                <select id="assignTutorSelect" className="input-control" defaultValue="2">
                  <option value="2">Ananya Sharma (M.Sc., B.Ed. • ₹2,500/mo • 96% Match)</option>
                  <option value="3">Rajesh Verma (B.Tech IIT Kanpur • ₹3,000/mo • 91% Match)</option>
                  <option value="4">Priya Mishra (M.A., CTET • ₹1,800/mo • 86% Match)</option>
                </select>
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-orange" onClick={() => {
                  const select = document.getElementById('assignTutorSelect');
                  handleAssignTutor(modalData.id, select.value);
                }}>Confirm Matching</button>
              </div>
            </div>
          </div>
        )}

        {activeModal === 'docReview' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Reject Document #{modalData.id}</h3>
              <div className="modal-form">
                <label style={{ fontSize: '12px', fontWeight: 600 }}>Rejection Reason (Sent to Teacher):</label>
                <textarea
                  id="docRejectReason"
                  className="input-control"
                  rows="3"
                  defaultValue="Document blurry or expired. Please upload a clear original color scan."
                />
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-reject" onClick={() => {
                  const val = document.getElementById('docRejectReason').value;
                  handleDocReview(modalData.id, 'Rejected', val);
                }}>Confirm Rejection</button>
              </div>
            </div>
          </div>
        )}

        {activeModal === 'userStatus' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>{modalData.isSuspended ? 'Reactivate' : 'Suspend'} User: {modalData.fullName}</h3>
              <div className="modal-form">
                <label style={{ fontSize: '12px', fontWeight: 600 }}>Reason / Audit Remarks:</label>
                <textarea
                  id="userStatusReason"
                  className="input-control"
                  rows="3"
                  defaultValue={modalData.isSuspended ? 'Resolved safety query; reactivating account.' : 'Policy violation or repeated non-attendance.'}
                />
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className={`btn ${modalData.isSuspended ? 'btn-approve' : 'btn-reject'}`} onClick={() => {
                  const reason = document.getElementById('userStatusReason').value;
                  handleToggleUserStatus(modalData.id, modalData.isSuspended, reason);
                }}>
                  Confirm {modalData.isSuspended ? 'Reactivation' : 'Suspension'}
                </button>
              </div>
            </div>
          </div>
        )}

        {activeModal === 'settlePayout' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Settle Payout #{modalData.id} (₹{modalData.amount})</h3>
              <div className="modal-form">
                <label style={{ fontSize: '12px', fontWeight: 600 }}>Beneficiary:</label>
                <input className="input-control" value={`${modalData.teacherName} (${modalData.bankUpi})`} disabled />
                <label style={{ fontSize: '12px', fontWeight: 600 }}>Bank / UPI Transaction Reference (UTR):</label>
                <input id="payoutUtrRef" className="input-control" defaultValue={`UTR${Date.now().toString().slice(-8)}`} />
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-approve" onClick={() => {
                  const utr = document.getElementById('payoutUtrRef').value;
                  handleSettlePayout(modalData.id, utr, `Disbursed to ${modalData.bankUpi}`);
                }}>Confirm Settlement</button>
              </div>
            </div>
          </div>
        )}

        {activeModal === 'addPromo' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Create New Promo Code</h3>
              <div className="modal-form">
                <input id="newPromoCode" placeholder="Promo Code (e.g. EXAM2026)" className="input-control" />
                <input id="newPromoPercent" type="number" placeholder="Discount Percent (e.g. 25)" className="input-control" />
                <input id="newPromoMax" type="number" placeholder="Max Discount (₹, e.g. 200)" className="input-control" />
                <input id="newPromoDate" placeholder="Valid Until (YYYY-MM-DD)" defaultValue="2026-12-31" className="input-control" />
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-orange" onClick={() => {
                  const code = document.getElementById('newPromoCode').value.trim();
                  const pct = parseInt(document.getElementById('newPromoPercent').value) || 20;
                  const max = parseFloat(document.getElementById('newPromoMax').value) || 100;
                  const date = document.getElementById('newPromoDate').value.trim();
                  if (!code) return;
                  handleAddPromo({ code, discountPercent: pct, maxDiscount: max, validUntil: date });
                }}>Save Promo Code</button>
              </div>
            </div>
          </div>
        )}

        {activeModal === 'viewProofScreenshot' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Payment Screenshot — Proof #{modalData.id}</h3>
              <p style={{ fontSize: '13px', color: '#5a657d', marginBottom: '10px' }}>
                <strong>{modalData.payerName}</strong> • ₹{modalData.amount} • UPI: <code>{modalData.payerUpiId}</code> • Phone: {modalData.payerPhone}
              </p>
              {modalData.screenshotUrl ? (
                <div style={{ textAlign: 'center', marginBottom: '12px' }}>
                  <img src={modalData.screenshotUrl} alt="Payment Screenshot" style={{ maxWidth: '100%', maxHeight: '55vh', borderRadius: '10px', border: '1px solid #dce3f0' }} />
                </div>
              ) : (
                <p style={{ color: '#dc2626' }}>No screenshot image URL attached.</p>
              )}
              <div className="modal-actions">
                <a href={modalData.screenshotUrl} target="_blank" rel="noreferrer" className="btn btn-outline">Open Full Image ↗</a>
                <button className="btn btn-orange" onClick={() => setActiveModal(null)}>Close</button>
              </div>
            </div>
          </div>
        )}

        {activeModal === 'teacherHistory' && (
          <div className="modal-overlay">
            <div className="modal-box" style={{ maxWidth: '920px', width: '95vw', maxHeight: '88vh', overflowY: 'auto' }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: '12px' }}>
                <h3>📜 Teacher Full History & Deleted Archive</h3>
                <button className="btn btn-outline btn-sm" onClick={() => setActiveModal(null)}>✕ Close</button>
              </div>
              {teacherHistoryLoading && <p>Loading teacher history...</p>}
              {!teacherHistoryLoading && teacherHistory && (
                <div style={{ display: 'grid', gap: '14px' }}>
                  <div style={{ padding: '12px', borderRadius: '10px', background: '#f8fafc', border: '1px solid #e2e8f0' }}>
                    <div style={{ fontWeight: 700, fontSize: '15px', color: '#0a1f5c' }}>
                      {teacherHistory.user?.fullName} • {teacherHistory.profile?.verificationStatus || 'Pending'}
                    </div>
                    <div style={{ fontSize: '12.5px', color: '#475569', marginTop: '4px' }}>
                      Email: {teacherHistory.user?.email || '-'} • Mobile: {teacherHistory.user?.mobileNumber || '-'} • City: {teacherHistory.user?.city || '-'}
                    </div>
                    <div style={{ fontSize: '12.5px', color: '#475569', marginTop: '4px' }}>
                      UPI ID: <code>{teacherHistory.profile?.paymentUpiId || 'Not set'}</code> • Pay Phone: {teacherHistory.profile?.paymentPhone || '-'}
                      {teacherHistory.profile?.paymentQrUrl && (
                        <>
                          {' • '}
                          <a href={teacherHistory.profile.paymentQrUrl.startsWith('http') ? teacherHistory.profile.paymentQrUrl : `${ROOT_API.replace(/\/api$/, '')}${teacherHistory.profile.paymentQrUrl}`} target="_blank" rel="noreferrer">View QR ↗</a>
                        </>
                      )}
                    </div>
                    <div style={{ display: 'flex', flexWrap: 'wrap', gap: '12px', marginTop: '8px', fontSize: '12.5px', fontWeight: 600 }}>
                      <span>Gross Sales: ₹{Number(teacherHistory.summary?.totalGrossRevenue || 0).toFixed(2)}</span>
                      <span>Net Earned: ₹{Number(teacherHistory.summary?.totalNetEarned || 0).toFixed(2)}</span>
                      <span style={{ color: '#c2410c' }}>Pending Payout: ₹{Number(teacherHistory.summary?.pendingPayoutAmount || 0).toFixed(2)}</span>
                      <span style={{ color: '#15803d' }}>Paid Out: ₹{Number(teacherHistory.summary?.paidOutAmount || 0).toFixed(2)}</span>
                      <span>Udhar Khata: ₹{Number(teacherHistory.profile?.udharKhataBalance || 0).toFixed(2)}</span>
                    </div>
                  </div>

                  <div style={{ display: 'flex', gap: '8px', alignItems: 'center', flexWrap: 'wrap' }}>
                    <strong>Filter Archive:</strong>
                    {['all', 'active', 'deleted'].map((f) => (
                      <button key={f} className={`btn btn-sm ${teacherHistoryFilter === f ? 'btn-orange' : 'btn-outline'}`} onClick={() => setTeacherHistoryFilter(f)}>
                        {f === 'all' ? 'All Items' : f === 'active' ? 'Active Only' : 'Deleted Archive Only'}
                      </button>
                    ))}
                  </div>

                  <div>
                    <h4 style={{ marginBottom: '6px' }}>Batches, Folders & Lectures ({(teacherHistory.batches || []).length})</h4>
                    {(teacherHistory.batches || [])
                      .filter((b) => teacherHistoryFilter === 'all' || (teacherHistoryFilter === 'deleted' ? b.isDeleted : !b.isDeleted))
                      .map((b) => (
                        <div key={`hb-${b.id}`} style={{ border: '1px solid #e2e8f0', borderRadius: '8px', padding: '10px', marginBottom: '8px', background: b.isDeleted ? '#fef2f2' : '#fff' }}>
                          <div style={{ display: 'flex', justifyContent: 'space-between', flexWrap: 'wrap', gap: '6px' }}>
                            <strong>{b.title} ({b.subject} • {b.classGrade}) — ₹{b.monthlyFee}</strong>
                            <span className={`badge ${b.isDeleted ? 'badge-red' : 'badge-green'}`}>
                              {b.isDeleted ? `DELETED (${b.deletedByRole || 'Teacher'})` : 'ACTIVE'}
                            </span>
                          </div>
                          <div style={{ fontSize: '11.5px', color: '#64748b' }}>
                            Created: {b.createdAt ? new Date(b.createdAt).toLocaleString() : '-'}
                            {b.deletedAt && ` • Deleted: ${new Date(b.deletedAt).toLocaleString()}`}
                            {` • Enrolled: ${b.enrolledStudents || 0}`}
                          </div>
                          {(b.folders || []).length > 0 && (
                            <div style={{ marginTop: '6px', paddingLeft: '10px', fontSize: '12px' }}>
                              {(b.folders || []).map((fld) => (
                                <div key={`hf-${fld.id}`} style={{ marginBottom: '4px' }}>
                                  <span>📁 <strong>{fld.folderName}</strong> {fld.isDeleted && <em style={{ color: '#b91c1c' }}>(Deleted)</em>}</span>
                                  <div style={{ paddingLeft: '14px', color: '#475569' }}>
                                    {(fld.items || []).map((it) => (
                                      <div key={`hi-${it.id}`}>• [{it.itemType}] {it.title} {it.isDeleted && <span style={{ color: '#b91c1c' }}>(Deleted)</span>}</div>
                                    ))}
                                  </div>
                                </div>
                              ))}
                            </div>
                          )}
                        </div>
                      ))}
                  </div>

                  <div>
                    <h4 style={{ marginBottom: '6px' }}>Notes & Study Materials ({(teacherHistory.materials || []).length})</h4>
                    <div className="table-wrap"><table>
                      <thead><tr><th>Title</th><th>Subject</th><th>Price</th><th>Status</th><th>Timestamps</th></tr></thead>
                      <tbody>
                        {(teacherHistory.materials || [])
                          .filter((m) => teacherHistoryFilter === 'all' || (teacherHistoryFilter === 'deleted' ? m.isDeleted : !m.isDeleted))
                          .map((m) => (
                            <tr key={`hm-${m.id}`} style={m.isDeleted ? { background: '#fef2f2' } : undefined}>
                              <td><strong>{m.title}</strong></td>
                              <td>{m.subject} ({m.classGrade})</td>
                              <td>{Number(m.price || 0) <= 0 ? 'FREE' : `₹${m.price}`}</td>
                              <td><span className={`badge ${m.isDeleted ? 'badge-red' : 'badge-green'}`}>{m.isDeleted ? 'DELETED (Archived)' : 'ACTIVE'}</span></td>
                              <td style={{ fontSize: '11px' }}>
                                Created: {m.createdAt ? new Date(m.createdAt).toLocaleString() : '-'}
                                {m.deletedAt && <div>Deleted: {new Date(m.deletedAt).toLocaleString()}</div>}
                              </td>
                            </tr>
                          ))}
                      </tbody>
                    </table></div>
                  </div>

                  <div>
                    <h4 style={{ marginBottom: '6px' }}>Test Series ({(teacherHistory.mockTests || []).length})</h4>
                    <div className="table-wrap"><table>
                      <thead><tr><th>Title</th><th>Subject</th><th>Price</th><th>MCQs</th><th>Status</th><th>Timestamps</th></tr></thead>
                      <tbody>
                        {(teacherHistory.mockTests || [])
                          .filter((t) => teacherHistoryFilter === 'all' || (teacherHistoryFilter === 'deleted' ? t.isDeleted : !t.isDeleted))
                          .map((t) => (
                            <tr key={`ht-${t.id}`} style={t.isDeleted ? { background: '#fef2f2' } : undefined}>
                              <td><strong>{t.title}</strong></td>
                              <td>{t.subject} ({t.classGrade})</td>
                              <td>{t.isFree || Number(t.price || 0) <= 0 ? 'FREE' : `₹${t.price}`}</td>
                              <td>{t.questionCount ?? 0}</td>
                              <td><span className={`badge ${t.isDeleted ? 'badge-red' : 'badge-green'}`}>{t.isDeleted ? 'DELETED (Archived)' : 'ACTIVE'}</span></td>
                              <td style={{ fontSize: '11px' }}>
                                Created: {t.createdAt ? new Date(t.createdAt).toLocaleString() : '-'}
                                {t.deletedAt && <div>Deleted: {new Date(t.deletedAt).toLocaleString()}</div>}
                              </td>
                            </tr>
                          ))}
                      </tbody>
                    </table></div>
                  </div>

                  <div>
                    <h4 style={{ marginBottom: '6px' }}>Payouts & Payment History ({(teacherHistory.payouts || []).length} Payouts • {(teacherHistory.transactions || []).length} Txns)</h4>
                    <div className="table-wrap"><table>
                      <thead><tr><th>Item</th><th>Gross</th><th>Commission</th><th>Net</th><th>Status</th><th>Ref / Date</th></tr></thead>
                      <tbody>
                        {(teacherHistory.payouts || []).map((p) => (
                          <tr key={`hp-${p.id}`}>
                            <td>{p.itemTitle}</td>
                            <td>₹{p.grossAmount}</td>
                            <td>₹{p.commissionAmount}</td>
                            <td><strong>₹{p.amount}</strong></td>
                            <td><span className={`badge ${p.status === 'Paid' ? 'badge-green' : 'badge-red'}`}>{p.status}</span></td>
                            <td style={{ fontSize: '11px' }}>{p.settlementReference || '-'} • {p.requestedAt ? new Date(p.requestedAt).toLocaleDateString() : '-'}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table></div>
                  </div>
                </div>
              )}
            </div>
          </div>
        )}

        {activeModal === 'resolveComplaint' && (
          <div className="modal-overlay">
            <div className="modal-box">
              <h3>Resolve Replacement Guarantee Ticket #{modalData.id}</h3>
              <p style={{ fontSize: '13px', color: '#5a657d', marginBottom: '10px' }}>
                Student: <strong>{modalData.studentName}</strong> • Claim: "{modalData.reason}"
              </p>
              <div className="modal-form">
                <label style={{ fontSize: '12px', fontWeight: 600 }}>Resolution Action:</label>
                <select id="resolveDecision" className="input-control" defaultValue="Approved">
                  <option value="Approved">Approve Zero-Risk Replacement (Free Tutor Re-match)</option>
                  <option value="Rejected">Reject Claim (Outside 14-Day Guarantee window)</option>
                </select>
                <label style={{ fontSize: '12px', fontWeight: 600 }}>Resolution Notes:</label>
                <textarea id="resolveNotes" className="input-control" rows="2" defaultValue="Tutor replacement approved under 14-Day Zero-Question Guarantee." />
              </div>
              <div className="modal-actions">
                <button className="btn btn-outline" onClick={() => setActiveModal(null)}>Cancel</button>
                <button className="btn btn-orange" onClick={() => {
                  const decision = document.getElementById('resolveDecision').value;
                  const notes = document.getElementById('resolveNotes').value;
                  handleResolveComplaint(modalData.id, decision, notes);
                }}>Submit Resolution</button>
              </div>
            </div>
          </div>
        )}
        {tab === 'overview' && (
          <footer style={{ marginTop: '24px', padding: '12px 8px', textAlign: 'center', fontSize: '11px', color: '#64748b', borderTop: '1px solid #e2e8f0' }}>
            Developed by Anil Prajapati • anilprajapati786ashok@gmail.com • 7307173589
          </footer>
        )}
      </main>
    </div>
  );
}
