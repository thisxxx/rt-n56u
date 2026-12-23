<!DOCTYPE html>
<html>
<head>
<title><#Web_Title#> - EasyTier</title>
<meta http-equiv="Content-Type" content="text/html; charset=utf-8">
<meta http-equiv="Pragma" content="no-cache">
<meta http-equiv="Expires" content="-1">

<link rel="shortcut icon" href="images/favicon.ico">
<link rel="icon" href="images/favicon.png">
<link rel="stylesheet" type="text/css" href="/bootstrap/css/bootstrap.min.css">
<link rel="stylesheet" type="text/css" href="/bootstrap/css/main.css">
<link rel="stylesheet" type="text/css" href="/bootstrap/css/engage.itoggle.css">

<script type="text/javascript" src="/jquery.js"></script>
<script type="text/javascript" src="/bootstrap/js/bootstrap.min.js"></script>
<script type="text/javascript" src="/bootstrap/js/engage.itoggle.min.js"></script>
<script type="text/javascript" src="/state.js"></script>
<script type="text/javascript" src="/general.js"></script>
<script type="text/javascript" src="/itoggle.js"></script>
<script type="text/javascript" src="/popup.js"></script>

<script>
<% login_state_hook(); %>
<% easytier_running(); %>

var $j = jQuery.noConflict();

	function initial(){
	show_banner(1);
	show_menu(5, 8, 4);
	show_footer();

	init_itoggle('et_autostart', et_quick_autostart);
	init_itoggle('et_config2_enable');

	if (!login_safe())
		E('btn_apply').disabled = true;

	E('et_state_hint').innerHTML = easytier_running() ? '当前状态：运行中' : '当前状态：未运行';
}


/* ================= 顶部控件 ================= */

/* EasyTier 不允许手动停止: 「重启服务」只做 restart, 底部「应用设置」只保存配置.
   真要停服务, 只能关掉「开机自动启动」, 重启后不再拉起.
   「开机自动启动」只写 nvram, 不动服务. */
function et_quick_apply(quick, name, val){
	if (!login_safe()){
		alert('当前不是局域网/HTTPS 安全会话，不允许修改 EasyTier');
		location.reload();
		return;
	}
	showLoading();
	var f = document.createElement('form');
	f.method = 'POST';
	f.action = '/Advanced_EasyTier_action.asp';
	f.target = 'hidden_frame';
	var kv = { 'et_quick': quick,
	           'action_mode': ' Apply ',
	           'current_page': 'Advanced_EasyTier_Content.asp',
	           'next_page': '' };
	if (name)
		kv[name] = val;
	for (var k in kv){
		var h = document.createElement('input');
		h.type = 'hidden';
		h.name = k;
		h.value = kv[k];
		f.appendChild(h);
	}
	document.body.appendChild(f);
	f.submit();
}

/* 重启服务: 会短暂断开 tun0 和叠加网络, 必须先确认 */
function et_restart_service(){
	if (!login_safe()){
		alert('当前不是局域网/HTTPS 安全会话，不允许修改 EasyTier');
		return;
	}
	if (trim_str(document.form.et_config1.value) == ''){
		alert('“配置文件 1（主）”没填，EasyTier 起不来。\n请先填写 TOML 配置再重启。');
		document.form.et_config1.focus();
		return;
	}
	if (!confirm('重启 EasyTier 会断开 tun0 和叠加网络约 2-5 秒，\n期间远端网段访问会中断。确定重启？'))
		return;
	et_quick_apply('restart');
}

function et_quick_autostart(){
	et_quick_apply('autostart', 'et_autostart', radio_value('et_autostart'));
}

function trim_str(s){
	return s.replace(/^\s+|\s+$/g, '');
}

function radio_value(name){
	var els = document.getElementsByName(name);
	for (var i = 0; i < els.length; i++)
		if (els[i].checked)
			return els[i].value;
	return '0';
}

/* ================= 表单提交 ================= */

function validForm(){
	if (!login_safe()){
		alert('当前不是局域网/HTTPS 安全会话，不允许修改 EasyTier');
		return false;
	}
	if (trim_str(document.form.et_config1.value) == ''){
		alert('“配置文件 1（主，必填）”不能为空。\n请参考下方示例填写 TOML 配置。');
		document.form.et_config1.focus();
		return false;
	}
	if (radio_value('et_config2_enable') == '1' && trim_str(document.form.et_config2.value) == ''){
		alert('已启用“配置文件 2”，但内容为空。\n请填写 TOML 内容，或关闭启用复选框。');
		document.form.et_config2.focus();
		return false;
	}
	return true;
}

function applyRule(){
	if (!validForm())
		return;

	showLoading();

	document.form.action_mode.value = " Apply ";
	document.form.current_page.value = "Advanced_EasyTier_Content.asp";
	document.form.next_page.value = "";
	document.form.submit();
}

/* 由 Advanced_EasyTier_action.asp 回调 */
function easytier_apply_done(ok, msg){
	hideLoading();
	if (ok)
		setTimeout(function(){ location.reload(); }, 200);
	else {
		/* 失败时也要刷新: 日志区和运行状态都还是"应用之前"的内容,
		 * 提示语里却让人去看日志 —— 不刷新等于让人看旧日志, 排不了错 */
		alert(msg);
		setTimeout(function(){ location.reload(); }, 300);
	}
}

function refresh_state(){
	location.reload();
}
</script>
</head>

<body onload="initial();" onUnLoad="return unload_body();">

<div class="wrapper">
    <div class="container-fluid" style="padding-right: 0px">
        <div class="row-fluid">
            <div class="span3"><center><div id="logo"></div></center></div>
            <div class="span9" >
                <div id="TopBanner"></div>
            </div>
        </div>
    </div>

    <div id="Loading" class="popup_bg"></div>

    <iframe name="hidden_frame" id="hidden_frame" src="" width="0" height="0" frameborder="0"></iframe>

    <form method="post" name="form" id="ruleForm" action="/Advanced_EasyTier_action.asp" target="hidden_frame">

    <input type="hidden" name="current_page" value="Advanced_EasyTier_Content.asp">
    <input type="hidden" name="next_page" value="">
    <input type="hidden" name="next_host" value="">
    <input type="hidden" name="sid_list" value="EasyTierConf;">
    <input type="hidden" name="group_id" value="">
    <input type="hidden" name="action_mode" value="">
    <input type="hidden" name="action_script" value="">

    <div class="container-fluid">
        <div class="row-fluid">
            <div class="span3">
                <!--Sidebar content-->
                <!--=====Beginning of Main Menu=====-->
                <div class="well sidebar-nav side_nav" style="padding: 0px;">
                    <ul id="mainMenu" class="clearfix"></ul>
                    <ul class="clearfix">
                        <li>
                            <div id="subMenu" class="accordion"></div>
                        </li>
                    </ul>
                </div>
            </div>

            <div class="span9">
                <!--Body content-->
                <div class="row-fluid">
                    <div class="span12">
                        <div class="box well grad_colour_dark_blue">
                            <h2 class="box_head round_top">EasyTier 组网</h2>
                            <div class="round_bottom">
                                <div class="row-fluid">
                                    <div id="tabMenu" class="submenuBlock"></div>
                                    <div class="alert alert-info" style="margin: 10px;">
                                        二进制: /usr/bin/easytier-core（命令行里叫 easytier-lite）&nbsp;|&nbsp;
                                        控制脚本: /usr/bin/easytier-start&nbsp;|&nbsp;
                                        日志: /tmp/easytier.log
                                    </div>

                                    <table width="100%" cellpadding="4" cellspacing="0" class="table">

                                        <tr>
                                            <th colspan="2" style="background-color: #E3E3E3;">开关</th>
                                        </tr>

                                        <tr>
                                            <th width="45%">EasyTier 服务</th>
                                            <td>
                                                <button class="btn btn-warning" type="button" onclick="et_restart_service();">重启服务</button>
                                                <span id="et_state_hint" style="color: #999; margin-left: 8px;"></span>
                                                <div style="color: #999; margin-top: 4px;">不提供手动停止：要停请关闭下面的「开机自动启动」，重启设备后不再拉起。</div>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th>开机自动启动</th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="et_autostart_on_of">
                                                        <input type="checkbox" id="et_autostart_fake" <% nvram_match_x("", "et_autostart", "1", "value=1 checked"); %><% nvram_match_x("", "et_autostart", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" value="1" name="et_autostart" id="et_autostart_1" <% nvram_match_x("", "et_autostart", "1", "checked"); %>><#checkbox_Yes#>
                                                    <input type="radio" value="0" name="et_autostart" id="et_autostart_0" <% nvram_match_x("", "et_autostart", "0", "checked"); %>><#checkbox_No#>
                                                </div>
                                                <span style="color: #999; margin-left: 8px;">开机后由 rc 调 easytier-start autostart</span>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th>日志等级</th>
                                            <td>
                                                <select name="et_log_level" class="input-medium">
                                                    <option value="error" <% nvram_match_x("", "et_log_level", "error", "selected"); %><% nvram_match_x("", "et_log_level", "", "selected"); %>>error</option>
                                                    <option value="warn" <% nvram_match_x("", "et_log_level", "warn", "selected"); %>>warn</option>
                                                    <option value="info" <% nvram_match_x("", "et_log_level", "info", "selected"); %>>info</option>
                                                    <option value="debug" <% nvram_match_x("", "et_log_level", "debug", "selected"); %>>debug</option>
                                                    <option value="trace" <% nvram_match_x("", "et_log_level", "trace", "selected"); %>>trace</option>
                                                    <option value="off" <% nvram_match_x("", "et_log_level", "off", "selected"); %>>off</option>
                                                </select>
                                                <div style="color: #999; margin-top: 4px;">
                                                    保存至 nvram <code>et_log_level</code>，默认 <code>error</code>；只保存配置，点上方「重启服务」后以 <code>--console-log-level</code> 生效，对多配置/多实例统一生效。
                                                </div>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th colspan="2" style="background-color: #E3E3E3;">config 配置文件</th>
                                        </tr>

                                        <tr>
                                            <th>配置文件 1（主，必填）</th>
                                            <td>
                                                <textarea name="et_config1" rows="14" wrap="off" class="span12" style="font-family:'Courier New', Courier, mono; font-size:12px;" placeholder="在此粘贴 TOML 配置，例如 [network_identity] 下的 network_name / network_secret ..."><% nvram_get_x("","et_config1"); %></textarea>
                                                <div style="color: #999; margin-top: 4px;">
                                                    保存至 nvram <code>et_config1</code>；重启服务时写入 <code>/tmp/easytier/config1.toml</code>，启用第二份时以第一个 <code>-c</code> 传给 core，与配置文件 2 并行运行（每份一个独立网络实例）；未启用第二份时单独以 <code>-c /tmp/easytier/config1.toml</code> 传给 core。
                                                    <br>
                                                    只保存配置，不重启服务；要让新配置生效，请点上方「重启服务」。
                                                </div>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th>配置文件 2：可选，启用后与配置文件 1 并行运行（第二个 -c）</th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="et_config2_enable_on_of">
                                                        <input type="checkbox" id="et_config2_enable_fake" <% nvram_match_x("", "et_config2_enable", "1", "value=1 checked"); %><% nvram_match_x("", "et_config2_enable", "0", "value=0"); %><% nvram_match_x("", "et_config2_enable", "", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" value="1" name="et_config2_enable" id="et_config2_enable_1" <% nvram_match_x("", "et_config2_enable", "1", "checked"); %>><#checkbox_Yes#>
                                                    <input type="radio" value="0" name="et_config2_enable" id="et_config2_enable_0" <% nvram_match_x("", "et_config2_enable", "0", "checked"); %><% nvram_match_x("", "et_config2_enable", "", "checked"); %>><#checkbox_No#>
                                                </div>
                                                <span style="color: #999; margin-left: 8px;">启用第二份 config（写入 <code>et_config2_enable</code>=1）</span>
                                                <div style="margin-top: 6px;">
                                                    <textarea name="et_config2" rows="12" wrap="off" class="span12" style="font-family:'Courier New', Courier, mono; font-size:12px;" placeholder="可选的第二份 TOML 配置；仅在上方启用且内容非空时生效"><% nvram_get_x("","et_config2"); %></textarea>
                                                </div>
                                                <div style="color: #999; margin-top: 4px;">
                                                    保存至 nvram <code>et_config2</code>；启用且非空时写入 <code>/tmp/easytier/config2.toml</code>，以第二个 <code>-c</code> 传给 core。每份配置创建一个独立网络实例并发运行，同一进程共用只读 RPC <code>127.0.0.1:15888</code>；本框须填一份完整配置。启用后每份都需自行填写 <code>listeners</code>、<code>ipv4</code>、<code>hostname</code>，监听端口错开，避免冲突。
                                                    <br>
                                                    只保存配置，不重启服务；要让新配置生效，请点上方「重启服务」。
                                                </div>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th colspan="2" style="background-color: #E3E3E3;">运行状态</th>
                                        </tr>

                                        <tr>
                                            <th>进程</th>
                                            <td>
                                                <% easytier_status(); %>
                                                <button class="btn btn-mini" type="button" style="margin-left: 12px;" onclick="refresh_state();"><#CTL_refresh#></button>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th>日志末尾 40 行</th>
                                            <td>
                                                <textarea rows="12" readonly="readonly" wrap="off" class="span12" style="font-family:'Courier New', Courier, mono; font-size:12px;"><% easytier_log(); %></textarea>
                                            </td>
                                        </tr>

                                    </table>

                                    <table width="100%" cellpadding="4" cellspacing="0" class="table">
                                        <tr>
                                            <td style="border: 0 none;">
                                                <center>
                                                    <input type="button" id="btn_apply" class="btn btn-primary" style="width: 219px" onclick="applyRule();" value="<#CTL_apply#>"/>

                                                    <div style="color: #999; margin-top: 6px;">只保存配置，不重启服务；要让新配置生效，请点上方「重启服务」。</div>
                                                </center>
                                            </td>
                                        </tr>
                                    </table>

                                    <div class="alert" style="margin: 10px; background-color: #F7F7F9; border: 1px solid #E1E1E8;">
                                        <b>config 文件写法（easytier-lite 全部可用参数）</b>
                                        <div style="margin-top: 4px; color: #777; font-size: 12px;">
                                            启动方式已改为 <code>easytier-core -c /tmp/easytier/config1.toml [-c /tmp/easytier/config2.toml]</code>，<b>不再拼命令行参数</b>。
                                            本页两个编辑框直接保存 TOML 文本到 nvram，由 <code>easytier-start</code> 落盘后传给 core。
                                            <b>注意（easytier-lite 0.3.4 多配置并行）</b>：<code>-c</code> 支持 <code>-c a.toml -c b.toml</code>、<code>-c a.toml b.toml</code>、<code>-c a.toml,b.toml</code> 三种写法（本固件用第一种），每个文件创建一个独立网络实例并发运行，同一进程共用只读 RPC <code>127.0.0.1:15888</code>；未启用第二份时配置文件 1 单独生效，启用且填写第二份时两份并行生效。
                                            <div style="margin-top: 4px;">
                                                ① 单文件（或不带 <code>-c</code>）时行为不变；命令行参数覆盖同名文件字段（本固件纯配置文件启动，不传其它命令行参数）。<br>
                                                ② 多份文件时，网络级参数（<code>--network-secret</code>、<code>--hostname</code>、<code>--ipv4</code>、<code>--peers</code>、<code>--listeners</code>、<code>--proxy-networks</code>、<code>--exit-nodes</code> 等）只作用于 <code>network_name</code> 与 <code>--network-name</code> 匹配的那一份（命令行参数如手动执行时）；节点级策略（各类角色开关、<code>--private-group</code>）对所有实例生效。<br>
                                                ③ 多份文件时若手动执行给了网络级参数却没给 <code>--network-name</code>，或 <code>--network-name</code> 未匹配到任何文件，会直接报错，不会静默忽略（本固件不传命令行参数，不受影响）。<br>
                                                ④ 默认 <code>tcp/udp 11010</code> 监听只在单网络模式自动补；多份文件时每份要自己写 <code>listeners</code>、<code>ipv4</code>、<code>hostname</code>，监听端口错开，避免抢同一端口。<br>
                                                ⑤ 多实例会起多个 tun 网卡（tun0 / tun1 ...），防火墙自动放行，并按两份配置的 <code>listeners</code> 放行对应协议端口。
                                            </div>
                                            下表把原命令行参数逐条对应到 TOML 字段；<b>布尔开关写 <code>true</code> / <code>false</code>（不加引号）</b>，字符串和数组元素都要加引号，<code>#</code> 开头为注释。
                                        </div>
                                        <table style="margin-top: 8px; font-size: 12px; border-collapse: collapse; width: 100%;">
                                            <tr style="background: #EFEFF3;">
                                                <th style="text-align: left; padding: 3px 6px; border-bottom: 1px solid #DDD;">原参数</th>
                                                <th style="text-align: left; padding: 3px 6px; border-bottom: 1px solid #DDD;">TOML 中的写法</th>
                                            </tr>
                                            <tr><td style="padding: 2px 6px;"><code>--network-name</code></td><td style="padding: 2px 6px;"><code>[network_identity]</code><br><code>network_name = "mynet"</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2">字符串，<b>必填</b>，同一网络内各节点必须一致</td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>--network-secret</code></td><td style="padding: 2px 6px;"><code>[network_identity]</code><br><code>network_secret = "s3cret"</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2">字符串，网络密钥，需与其它节点一致；省略即无密钥</td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>--ipv4</code></td><td style="padding: 2px 6px;">顶层 <code>ipv4 = "10.126.126.1/24"</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2">字符串，静态虚拟地址（带掩码）；<b>与 <code>dhcp</code> 互斥</b>，同时出现以静态为准</td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>-d</code> / <code>--dhcp</code></td><td style="padding: 2px 6px;">顶层 <code>dhcp = true</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2">布尔开关，由网络内开了 DHCP 的节点自动分虚拟 IP；<b>与 <code>ipv4</code> 互斥</b></td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>--no-tun</code></td><td style="padding: 2px 6px;"><code>[flags]</code><br><code>no_tun = true</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2">布尔开关，<code>true</code>=不建虚拟网卡（纯中继/子网代理）；<code>false</code>=建 TUN，建议显式写出</td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>--exit-node</code></td><td style="padding: 2px 6px;">顶层 <code>exit_nodes = ["10.126.126.2"]</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2">数组，可填多个虚拟 IPv4；本机流量经列表中的节点出公网。注意与 <code>[flags] enable_exit_node</code>（允许别人经本机出网）不同</td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>--enable-kcp-proxy</code></td><td style="padding: 2px 6px;"><code>[flags]</code><br><code>enable_kcp_proxy = true</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2">布尔开关，KCP over UDP 承载流量，弱网/高丢包更稳，代价是多耗 CPU</td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>-p</code> / <code>--peers</code></td><td style="padding: 2px 6px;"><code>[[peer]]</code><br><code>uri = "tcp://公网节点:11010"</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2"><b>可重复项</b>：每写一个对等节点就加一段 <code>[[peer]]</code>，例如 <code>tcp://</code>、<code>udp://</code> 均可</td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>-n</code> / <code>--proxy-networks</code></td><td style="padding: 2px 6px;"><code>[[proxy_network]]</code><br><code>cidr = "192.168.2.0/24"</code><br><code>mapped_cidr = "10.0.0.0/24"</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2"><b>可重复项</b>：每段一个本地子网；映射写法用 <code>mapped_cidr</code>（掩码长度需与 <code>cidr</code> 一致），对应原 <code>192.168.2.0/24-&gt;10.0.0.0/24</code></td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>--private-group</code></td><td style="padding: 2px 6px;"><code>[[private_group]]</code><br><code>network_name = "朋友网络"</code><br><code>network_secret = "朋友密钥"</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2"><b>可重复项</b>，私有模式白名单；配合 <code>[flags] private_mode = true</code>。只按名字放行时省略 <code>network_secret</code>（对应原 <code>名字#</code>）</td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>--hostname</code></td><td style="padding: 2px 6px;">顶层 <code>hostname = "k2p-客厅"</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2">字符串，节点显示名，最长 32 字符；留空/省略则用系统主机名</td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>-l</code> / <code>--listeners</code></td><td style="padding: 2px 6px;">顶层 <code>listeners = ["tcp://0.0.0.0:11010", "udp://0.0.0.0:11010"]</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2"><b>数组，可多值</b>；省略时缺省 <code>tcp+udp 0.0.0.0:11010</code>。<b>与 <code>listeners = []</code> 互斥</b></td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>--no-listener</code></td><td style="padding: 2px 6px;">顶层 <code>listeners = []</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2">数组写成空即不监听、只主动出连（纯客户端/只出不进）；TOML 里没有 <code>no_listener</code> 开关，不要和上面的监听地址同时写</td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>--console-log-level</code></td><td style="padding: 2px 6px;"><b>不写入 config</b>；由页面「日志等级」下拉框设置，启动时转为 <code>--console-log-level</code></td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2">日志是<b>进程级</b>的：一个进程加载多份配置 / 运行多个实例时共用一套日志，只能统一设一个级别。lite 0.3.4 只能在启动时通过命令行 <code>--console-log-level</code> 指定（<code>trace</code> / <code>debug</code> / <code>info</code> / <code>warn</code> / <code>error</code> / <code>off</code>，默认 <code>info</code>）；TOML 的 <code>[console_logger]</code> / <code>[file_logger]</code> 会被静默忽略，lite 未实现文件日志。本固件默认 <code>error</code>，由面板「日志等级」下拉框写入 nvram <code>et_log_level</code>，点上方「重启服务」后以 <code>--console-log-level</code> 生效</td></tr>
                                            <tr><td style="padding: 2px 6px;"><code>--help</code> / <code>--version</code></td><td style="padding: 2px 6px;">—</td></tr>
                                            <tr><td style="padding: 2px 6px 8px 6px; color: #666; border-bottom: 1px solid #EEE;" colspan="2">在 SSH 里确认当前二进制版本与可用参数</td></tr>
                                        </table>
                                        <div style="margin-top: 6px; color: #777; font-size: 12px;">
                                            <b>关键互斥与约定</b>：
                                            ① <code>ipv4</code> 与 <code>dhcp</code> 二选一（都不写则本机没有虚拟 IP，仅作中继 / 子网代理）；
                                            ② <code>listeners = []</code> 与 <code>listeners = [...]</code> 互斥（要入连就保留监听地址，只出不进就写空数组）；
                                            ③ <code>[[peer]]</code> / <code>[[proxy_network]]</code> / <code>[[private_group]]</code> 是<b>段名单数、可重复多段</b>；
                                            ④ <code>[flags]</code> 里常用的还有 <code>private_mode = true</code>、<code>use_smoltcp = true</code>、<code>proxy_forward_by_system = true</code>、<code>relay_all_peer_rpc = true</code>、<code>latency_first = true</code>，建议把关键开关显式写出，不依赖缺省值。
                                        </div>

                                        <div style="margin-top: 8px;"><b>完整 config 示例</b></div>
<pre style="margin: 6px 0 0 0; font-size: 12px; line-height: 1.5;"># 1) 基础入网：静态虚拟 IP + 一个对等节点 + 代理自己 LAN 网段（填到「配置文件 1」）
# 顶层键必须写在任何 [表] / [[段]] 之前
hostname = "k2p-router"
ipv4 = "10.126.126.1/24"
listeners = ["tcp://0.0.0.0:11010", "udp://0.0.0.0:11010"]

[network_identity]
network_name = "mynet"
network_secret = "change-me-secret"

[[peer]]
uri = "tcp://公网节点:11010"

[[proxy_network]]
cidr = "192.168.2.0/24"

[flags]
no_tun = false
private_mode = true
use_smoltcp = true
proxy_forward_by_system = true

# 2) 多节点 + 多子网 + 子网映射 + 多个私有组（值重复几项就写几段）
hostname = "k2p-multinet"
dhcp = true

[network_identity]
network_name = "mynet"
network_secret = "change-me-secret"

[[peer]]
uri = "tcp://公网节点1:11010"

[[peer]]
uri = "udp://公网节点2:11010"

[[proxy_network]]
cidr = "192.168.2.0/24"

[[proxy_network]]
cidr = "192.168.3.0/24"

# 把本机可达的 192.168.4.0/24 映射成虚拟网里的 10.10.4.0/24（掩码长度须一致）
[[proxy_network]]
cidr = "192.168.4.0/24"
mapped_cidr = "10.10.4.0/24"

[[private_group]]
network_name = "朋友网络"
network_secret = "朋友密钥"

[[private_group]]
network_name = "公司"
network_secret = "另一个密钥"

[flags]
no_tun = false
private_mode = true
enable_kcp_proxy = true

# 3) 纯中继 / 只出不进：不分配虚拟 IP、不建 TUN、不监听任何端口
listeners = []

[network_identity]
network_name = "mynet"
network_secret = "change-me-secret"

[[peer]]
uri = "tcp://公网节点:11010"

[flags]
no_tun = true
private_mode = true

# 4) 出口节点用法：本机流量走 10.126.126.2 出公网（不是「允许别人走本机」）
ipv4 = "10.126.126.3/24"
exit_nodes = ["10.126.126.2"]

[network_identity]
network_name = "mynet"
network_secret = "change-me-secret"

[[peer]]
uri = "tcp://公网节点:11010"

[flags]
no_tun = false</pre>

                                        <div style="margin-top: 8px;"><b>双配置并行示例</b></div>
<pre style="margin: 6px 0 0 0; font-size: 12px; line-height: 1.5;"># 勾选「配置文件 2」前面的启用开关并填写内容后，启动命令变成：
# easytier-core -c /tmp/easytier/config1.toml -c /tmp/easytier/config2.toml
# easytier-lite 0.3.4 为每份配置创建一个独立网络实例并发运行，共用同一进程与只读 RPC 127.0.0.1:15888；
# 两份各自是完整配置，listeners 端口要错开，避免抢同一端口。

# --- 配置文件 1（主，第一个 -c）：独立网络实例 1，tun0 ---
hostname = "k2p-router"
ipv4 = "10.126.126.1/24"
listeners = ["tcp://0.0.0.0:11010", "udp://0.0.0.0:11010"]

[network_identity]
network_name = "mynet"
network_secret = "change-me-secret"

[[peer]]
uri = "tcp://公网节点:11010"

[flags]
no_tun = false
private_mode = true

# --- 配置文件 2（可选，需勾选启用，第二个 -c）：独立网络实例 2，tun1 ---
hostname = "k2p-router-backup"
ipv4 = "10.126.127.1/24"
listeners = ["tcp://0.0.0.0:11011", "udp://0.0.0.0:11011"]

[network_identity]
network_name = "mynet2"
network_secret = "change-me-secret-2"

[[peer]]
uri = "tcp://备用节点:11011"

[[proxy_network]]
cidr = "192.168.3.0/24"

[flags]
no_tun = false
private_mode = true</pre>
                                        <div style="margin-top: 6px; color: #777;">
                                            实际启动命令快照每次「重启服务」后会生成在 <code>/tmp/easytier/run.sh</code>；
                                            两份 config 分别落盘为 <code>/tmp/easytier/config1.toml</code> 与 <code>/tmp/easytier/config2.toml</code>；
                                            启用双配置时每份各创建一个独立网络实例、各起一个 tun 网卡（tun0 / tun1 ...），防火墙自动放行；
                                            防火墙会按这两份文件里的 <code>listeners</code> 放行对应协议端口。
                                            跑起来后可用 <code>tail -f /tmp/easytier.log</code> 查看启动命令与错误；TOML 语法写错时 core 会直接退出，日志里会打印解析失败位置。
                                        </div>
                                    </div>

                                </div>
                            </div>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>

    </form>

    <div id="footer"></div>
</div>
</body>
</html>
