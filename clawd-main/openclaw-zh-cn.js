// OpenClaw 汉化脚本
// 在浏览器控制台运行此脚本，或作为书签脚本使用

const translations = {
  // 通用
  'Clawdbot Control': 'Clawdbot 控制面板',
  'Settings': '设置',
  'Logs': '日志',
  'Agents': '代理',
  'Channels': '频道',
  'Sessions': '会话',
  'Cron': '定时任务',
  'Tools': '工具',
  'Status': '状态',
  'Health': '健康状态',
  'Connected': '已连接',
  'Disconnected': '已断开',
  'Connecting...': '连接中...',
  'Send': '发送',
  'Clear': '清空',
  'Export': '导出',
  'Import': '导入',
  'Save': '保存',
  'Cancel': '取消',
  'Delete': '删除',
  'Edit': '编辑',
  'Add': '添加',
  'Close': '关闭',
  'Open': '打开',
  'Refresh': '刷新',
  'Search': '搜索',
  'Filter': '过滤',
  'All': '全部',
  'None': '无',
  
  // 标签页
  'Chat': '聊天',
  'Config': '配置',
  'Exec Approvals': '执行批准',
  'Devices': '设备',
  'Skills': '技能',
  
  // 状态信息
  'Gateway connected': '网关已连接',
  'Gateway disconnected': '网关已断开',
  'No active sessions': '无活跃会话',
  'No messages': '无消息',
  'Loading...': '加载中...',
  
  // 配置相关
  'Model': '模型',
  'Workspace': '工作区',
  'Identity': '身份',
  'Theme': '主题',
  'Heartbeat': '心跳',
  'Max concurrent': '最大并发数',
  
  // 日志级别
  'Trace': '跟踪',
  'Debug': '调试',
  'Info': '信息',
  'Warn': '警告',
  'Error': '错误',
  'Fatal': '致命错误',
};

function translateText(node) {
  if (node.nodeType === Node.TEXT_NODE) {
    const text = node.textContent.trim();
    if (translations[text]) {
      node.textContent = translations[text];
    }
  } else if (node.nodeType === Node.ELEMENT_NODE) {
    // 翻译属性
    if (node.title && translations[node.title]) {
      node.title = translations[node.title];
    }
    if (node.placeholder && translations[node.placeholder]) {
      node.placeholder = translations[node.placeholder];
    }
    if (node.ariaLabel && translations[node.ariaLabel]) {
      node.ariaLabel = translations[node.ariaLabel];
    }
    
    // 递归处理子节点
    node.childNodes.forEach(translateText);
  }
}

// 初始翻译
document.addEventListener('DOMContentLoaded', () => {
  setTimeout(() => {
    translateText(document.body);
  }, 1000);
});

// 监听动态内容变化
const observer = new MutationObserver((mutations) => {
  mutations.forEach((mutation) => {
    mutation.addedNodes.forEach(translateText);
  });
});

observer.observe(document.body, {
  childList: true,
  subtree: true
});

console.log('OpenClaw 汉化脚本已加载');