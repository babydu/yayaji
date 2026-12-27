<?php
/**
 * 芽芽记官网反馈接口：校验后通过 SMTP 直接发送邮件，不落库。
 *
 * 配置优先级：上级目录 yayaji-feedback.config.php → 同目录 feedback.config.php → 环境变量 FEEDBACK_*。
 * 真实配置只放在服务器上，仓库内仅保留 feedback.config.example.php。
 */

declare(strict_types=1);

date_default_timezone_set('Asia/Shanghai');

header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store');
header('X-Content-Type-Options: nosniff');

$config = load_config();
if ($config === null) {
    respond(503, false, '反馈通道尚未配置，请稍后再试');
}

cors($config);

if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    respond(405, false, '仅支持 POST 请求');
}

$payload = read_payload();
$message = trim((string)($payload['message'] ?? ''));
$email = trim((string)($payload['email'] ?? ''));
$name = clean_line((string)($payload['name'] ?? ''));
$contact = clean_line((string)($payload['contact'] ?? ''));
$type = (string)($payload['type'] ?? 'other');
$lang = (string)($payload['lang'] ?? 'zh-CN');
$page = clean_line((string)($payload['page'] ?? ''));
$honeypot = trim((string)($payload['website'] ?? ''));

// 机器人通常会自动填写隐藏字段；静默返回成功，避免被探测。
if ($honeypot !== '') {
    respond(200, true, '已收到');
}

// 表单从渲染到提交不足 1.5 秒时视为异常提交。
$elapsed = (int)($payload['elapsed_ms'] ?? 0);
if ($elapsed > 0 && $elapsed < 1500) {
    respond(422, false, '提交过快，请稍后再试');
}

$messageLength = text_length($message);
if ($messageLength < 5 || $messageLength > 2000) {
    respond(422, false, '反馈内容需为 5–2000 字');
}
if ($email !== '' && (text_length($email) > 120 || !filter_var($email, FILTER_VALIDATE_EMAIL))) {
    respond(422, false, '邮箱格式不正确');
}
if (text_length($name) > 40) {
    respond(422, false, '称呼最多 40 字');
}
if (text_length($contact) > 120) {
    respond(422, false, '联系方式最多 120 字');
}
if (text_length($page) > 300) {
    $page = text_slice($page, 300);
}

$typeLabels = [
    'issue' => '问题反馈',
    'idea' => '功能建议',
    'privacy' => '隐私与数据',
    'other' => '其他',
];
if (!isset($typeLabels[$type])) {
    $type = 'other';
}
$langLabels = ['zh-CN' => '简体中文', 'zh-TW' => '繁體中文', 'en' => 'English'];
if (!isset($langLabels[$lang])) {
    $lang = 'zh-CN';
}

$ip = client_ip($config);
if ($ip === '' || !allow_request($ip)) {
    respond(429, false, '提交过于频繁，请十分钟后再试');
}

$subject = ($config['subject_prefix'] ?? '[芽芽记反馈]') . $typeLabels[$type];
$body = implode("\n", [
    '芽芽记官网收到一条新反馈',
    '',
    '类型：' . $typeLabels[$type],
    '称呼：' . ($name !== '' ? $name : '未填写'),
    '邮箱：' . ($email !== '' ? $email : '未填写'),
    '其他联系方式：' . ($contact !== '' ? $contact : '未填写'),
    '页面语言：' . $langLabels[$lang],
    '时间：' . date('Y-m-d H:i:s') . ' (' . date_default_timezone_get() . ')',
    'IP：' . $ip,
    '页面：' . $page,
    '',
    '------------------------------',
    $message,
]);

$error = '';
if (!smtp_send($config, $subject, $body, $email, $error)) {
    error_log('[yayaji-feedback] send failed: ' . $error);
    respond(502, false, '邮件发送失败，请稍后重试或改用 GitHub Issues');
}

respond(200, true, '已收到，感谢你的反馈');

function respond(int $status, bool $ok, string $message): void
{
    http_response_code($status);
    echo json_encode(['ok' => $ok, 'message' => $message], JSON_UNESCAPED_UNICODE);
    exit;
}

/** 只允许站点的公开来源跨域提交。 */
function cors(array $config): void
{
    $origin = (string)($_SERVER['HTTP_ORIGIN'] ?? '');
    $allowed = $config['allowed_origins'] ?? [
        'https://yayaji.foxzzz.site',
        'https://www.yayaji.foxzzz.site',
        'https://foxzzz.site',
        'https://www.foxzzz.site',
        'https://babydu.github.io',
    ];
    if ($origin !== '' && in_array($origin, $allowed, true)) {
        header('Access-Control-Allow-Origin: ' . $origin);
        header('Vary: Origin');
        header('Access-Control-Allow-Methods: POST, OPTIONS');
        header('Access-Control-Allow-Headers: Content-Type');
        header('Access-Control-Max-Age: 86400');
    }
    if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') {
        http_response_code($origin !== '' && in_array($origin, $allowed, true) ? 204 : 403);
        exit;
    }
}

function load_config(): ?array
{
    // 芽芽记专用配置优先：接口可能与其他站点的 feedback.php 共用目录，避免误读同目录配置。
    $candidates = [
        dirname(__DIR__, 2) . '/yayaji-feedback.config.php',
        __DIR__ . '/feedback.config.php',
    ];
    $config = [];
    foreach ($candidates as $file) {
        if (is_file($file)) {
            $loaded = require $file;
            if (is_array($loaded)) {
                $config = $loaded;
                break;
            }
        }
    }
    $envMap = [
        'smtp_host' => 'FEEDBACK_SMTP_HOST',
        'smtp_port' => 'FEEDBACK_SMTP_PORT',
        'smtp_secure' => 'FEEDBACK_SMTP_SECURE',
        'smtp_user' => 'FEEDBACK_SMTP_USER',
        'smtp_pass' => 'FEEDBACK_SMTP_PASS',
        'from' => 'FEEDBACK_FROM',
        'from_name' => 'FEEDBACK_FROM_NAME',
        'to' => 'FEEDBACK_TO',
        'trusted_proxies' => 'FEEDBACK_TRUSTED_PROXIES',
        'trusted_proxy_hops' => 'FEEDBACK_TRUSTED_PROXY_HOPS',
    ];
    foreach ($envMap as $key => $env) {
        $value = getenv($env);
        if ($value !== false && $value !== '') {
            $config[$key] = $value;
        }
    }
    foreach (['smtp_host', 'smtp_user', 'smtp_pass', 'from', 'to'] as $required) {
        if (empty($config[$required])) {
            return null;
        }
    }
    $config['smtp_port'] = (int)($config['smtp_port'] ?? 465);
    $config['smtp_secure'] = strtolower((string)($config['smtp_secure'] ?? 'ssl'));
    $config['from_name'] = (string)($config['from_name'] ?? '芽芽记官网');
    $config['subject_prefix'] = (string)($config['subject_prefix'] ?? '[芽芽记反馈]');
    $proxies = $config['trusted_proxies'] ?? [];
    if (is_string($proxies)) {
        $proxies = array_map('trim', explode(',', $proxies));
    }
    $config['trusted_proxies'] = array_values(array_filter(
        is_array($proxies) ? $proxies : [],
        static fn ($ip): bool => is_string($ip) && filter_var($ip, FILTER_VALIDATE_IP) !== false,
    ));
    $hops = (int)($config['trusted_proxy_hops'] ?? 1);
    $config['trusted_proxy_hops'] = $hops > 0 ? $hops : 1;
    return $config;
}

function read_payload(): array
{
    $raw = file_get_contents('php://input') ?: '';
    $contentType = strtolower((string)($_SERVER['CONTENT_TYPE'] ?? ''));
    if (strpos($contentType, 'application/json') !== false) {
        $data = json_decode($raw, true);
        return is_array($data) ? $data : [];
    }
    return is_array($_POST) ? $_POST : [];
}

function clean_line(string $value): string
{
    $value = str_replace(["\r", "\n", "\0"], ' ', $value);
    return trim(preg_replace('/\s+/u', ' ', $value) ?? '');
}

function text_length(string $value): int
{
    return function_exists('mb_strlen') ? mb_strlen($value, 'UTF-8') : strlen($value);
}

function text_slice(string $value, int $length): string
{
    return function_exists('mb_substr') ? mb_substr($value, 0, $length, 'UTF-8') : substr($value, 0, $length);
}

/** 仅当直连来源是配置里的可信反代时才采信 X-Forwarded-For，否则用 REMOTE_ADDR。 */
function client_ip(array $config = []): string
{
    $remote = (string)($_SERVER['REMOTE_ADDR'] ?? '');
    if (!filter_var($remote, FILTER_VALIDATE_IP)) {
        return '';
    }
    $trusted = $config['trusted_proxies'] ?? [];
    if (!is_array($trusted) || !in_array($remote, $trusted, true)) {
        return $remote;
    }

    // 从右往左剥离 hops 个可信代理（含直连 REMOTE_ADDR），
    // 任一层不可信、跳数不足或结果不是合法 IP 时返回空串并拒绝请求。
    $chain = array_values(array_filter(
        array_map('trim', explode(',', (string)($_SERVER['HTTP_X_FORWARDED_FOR'] ?? ''))),
        static fn (string $item): bool => $item !== ''
    ));
    $hops = max(1, (int)($config['trusted_proxy_hops'] ?? 1));
    $hop = $remote;
    for ($i = 0; $i < $hops; $i++) {
        if ($hop === null || !in_array($hop, $trusted, true)) {
            return '';
        }
        $hop = $chain === [] ? null : array_pop($chain);
    }
    // 转发链多出的层级必须来自可信代理，否则说明链首可被伪造。
    if ($chain !== [] && !in_array($chain[0], $trusted, true)) {
        return '';
    }
    return $hop !== null && filter_var($hop, FILTER_VALIDATE_IP) ? $hop : '';
}

/** 同一 IP 十分钟内最多 3 次，避免表单被滥用。 */
function allow_request(string $ip): bool
{
    if ($ip === '') {
        return false;
    }
    $dir = sys_get_temp_dir() . '/yayaji-feedback';
    if (!is_dir($dir) && !@mkdir($dir, 0700, true) && !is_dir($dir)) {
        return false;
    }
    $file = $dir . '/' . sha1($ip) . '.json';
    $now = time();
    $handle = @fopen($file, 'c+');
    if ($handle === false) {
        return false;
    }
    $allowed = true;
    if (flock($handle, LOCK_EX)) {
        $raw = stream_get_contents($handle);
        $times = json_decode((string)$raw, true);
        $times = is_array($times) ? array_values(array_filter($times, static function ($t) use ($now) {
            return is_int($t) && $t > $now - 600;
        })) : [];
        if (count($times) >= 3) {
            $allowed = false;
        } else {
            $times[] = $now;
            ftruncate($handle, 0);
            rewind($handle);
            fwrite($handle, json_encode($times));
            fflush($handle);
        }
        flock($handle, LOCK_UN);
    }
    fclose($handle);
    return $allowed;
}

function smtp_send(array $config, string $subject, string $body, string $replyTo, string &$error): bool
{
    $host = (string)$config['smtp_host'];
    $port = (int)$config['smtp_port'];
    $secure = (string)$config['smtp_secure'];
    $remote = ($secure === 'ssl' ? 'ssl://' : '') . $host . ':' . $port;

    $context = stream_context_create(['ssl' => ['verify_peer' => true, 'verify_peer_name' => true]]);
    $socket = @stream_socket_client($remote, $errno, $errstr, 15, STREAM_CLIENT_CONNECT, $context);
    if ($socket === false) {
        $error = 'connect ' . $errno . ' ' . $errstr;
        return false;
    }
    stream_set_timeout($socket, 15);

    $read = static function (array $expect) use ($socket, &$error): bool {
        $lines = [];
        while (($line = fgets($socket, 1024)) !== false) {
            $lines[] = rtrim($line, "\r\n");
            if (strlen($line) < 4 || $line[3] === ' ') {
                break;
            }
        }
        if ($lines === []) {
            $error = 'empty response';
            return false;
        }
        $code = (int)substr((string)end($lines), 0, 3);
        if (!in_array($code, $expect, true)) {
            $error = implode(' | ', $lines);
            return false;
        }
        return true;
    };
    $write = static function (string $command) use ($socket): void {
        fwrite($socket, $command . "\r\n");
    };

    if (!$read([220])) {
        fclose($socket);
        return false;
    }
    $hostname = (string)($_SERVER['SERVER_NAME'] ?? 'localhost');
    $write('EHLO ' . $hostname);
    if (!$read([250])) {
        fclose($socket);
        return false;
    }
    if ($secure === 'tls') {
        $write('STARTTLS');
        if (!$read([220]) || !@stream_socket_enable_crypto($socket, true, STREAM_CRYPTO_METHOD_TLS_CLIENT)) {
            $error = $error !== '' ? $error : 'starttls failed';
            fclose($socket);
            return false;
        }
        $write('EHLO ' . $hostname);
        if (!$read([250])) {
            fclose($socket);
            return false;
        }
    }
    $write('AUTH LOGIN');
    if (!$read([334])) {
        fclose($socket);
        return false;
    }
    $write(base64_encode((string)$config['smtp_user']));
    if (!$read([334])) {
        fclose($socket);
        return false;
    }
    $write(base64_encode((string)$config['smtp_pass']));
    if (!$read([235])) {
        fclose($socket);
        return false;
    }

    $from = (string)$config['from'];
    $write('MAIL FROM:<' . $from . '>');
    if (!$read([250])) {
        fclose($socket);
        return false;
    }
    $write('RCPT TO:<' . (string)$config['to'] . '>');
    if (!$read([250, 251])) {
        fclose($socket);
        return false;
    }
    $write('DATA');
    if (!$read([354])) {
        fclose($socket);
        return false;
    }

    $headers = [
        'Date: ' . date('r'),
        'From: =?UTF-8?B?' . base64_encode((string)$config['from_name']) . '?= <' . $from . '>',
        'To: <' . (string)$config['to'] . '>',
        'Subject: =?UTF-8?B?' . base64_encode($subject) . '?=',
        'Message-ID: <' . bin2hex(random_bytes(8)) . '@' . $hostname . '>',
        'X-Mailer: Yayaji-Feedback',
        'MIME-Version: 1.0',
        'Content-Type: text/plain; charset=UTF-8',
        'Content-Transfer-Encoding: base64',
    ];
    if ($replyTo !== '' && filter_var($replyTo, FILTER_VALIDATE_EMAIL)) {
        $headers[] = 'Reply-To: <' . $replyTo . '>';
    }
    $data = implode("\r\n", $headers) . "\r\n\r\n" . chunk_split(base64_encode($body), 76, "\r\n");
    fwrite($socket, $data . "\r\n.\r\n");
    if (!$read([250])) {
        fclose($socket);
        return false;
    }
    $write('QUIT');
    fclose($socket);
    return true;
}
