<?php
/**
 * 反馈接口配置模板。
 *
 * 复制为服务器本地配置后填写真实值，不要提交到仓库：
 *   - 与本文件同目录的 feedback.config.php，或
 *   - 站点根目录（网站 index 的上一级）的 yayaji-feedback.config.php
 * 也可以改用环境变量 FEEDBACK_SMTP_HOST / FEEDBACK_SMTP_PORT / FEEDBACK_SMTP_SECURE /
 * FEEDBACK_SMTP_USER / FEEDBACK_SMTP_PASS / FEEDBACK_FROM / FEEDBACK_FROM_NAME / FEEDBACK_TO，
 * 以及 FEEDBACK_TRUSTED_PROXIES（逗号分隔 IP）/ FEEDBACK_TRUSTED_PROXY_HOPS。
 */

return [
    'smtp_host' => 'smtp.qiye.aliyun.com',
    'smtp_port' => 465,
    'smtp_secure' => 'ssl',
    'smtp_user' => 'REPLACE_WITH_SMTP_USER',
    'smtp_pass' => 'REPLACE_WITH_SMTP_PASSWORD',
    'from' => 'REPLACE_WITH_SMTP_USER',
    'from_name' => '芽芽记官网',
    'to' => 'REPLACE_WITH_RECEIVER',
    'subject_prefix' => '[芽芽记反馈]',
    // 仅当直连来源是可信反代时才采信 X-Forwarded-For；留空则只用 REMOTE_ADDR。
    // 有 CDN/反代时填其出口 IP（不支持 CIDR/域名），hops 为从右往左剥离的可信层数（含直连代理）。
    'trusted_proxies' => [],
    'trusted_proxy_hops' => 1,
    'allowed_origins' => [
        'https://yayaji.foxzzz.site',
        'https://www.yayaji.foxzzz.site',
        'https://foxzzz.site',
        'https://www.foxzzz.site',
        'https://babydu.github.io',
    ],
];
