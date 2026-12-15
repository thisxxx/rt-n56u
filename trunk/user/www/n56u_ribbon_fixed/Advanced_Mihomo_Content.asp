<!DOCTYPE html>
<html>
<head>
<title><#Web_Title#> - Mihomo</title>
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
<% mihomo_running(); %>

var $j = jQuery.noConflict();

/* 「启用」的目标状态由 JS 自己维护。
 * itoggle.js 用 .attr('checked') 去同步隐藏 radio, 浏览器不会因此更新 radio 的
 * checked 属性, 所以 radio_value('mh_enable_ui') 读到的常是页面加载时的旧值 ——
 * 之前点「开」实际传上去的是 0, 后端一直执行 stop。这里以变量为准。 */
var mh_enable_state = '0';
var mh_pending_target = '';
/* fake-ip 与 enable 同理: itoggle 只改 radio 的 attribute, checked 属性可能是旧值,
 * 目标状态由 JS 自己维护, 初值取页面加载时服务端按 nvram 渲染的值。 */
var mh_fakeip_state = '0';
/* watchdog 与 enable/fakeip 同理: 目标状态由 JS 自己维护 */
var mh_watchdog_state = '0';
/* 开关提交到回调之间置灰: 带锁的 fakeip 切换是同步的(十几秒), 期间不能连点,
 * 否则后一次请求会和前一次抢 .update.lock, 抢不到的那次虽然会失败回报,
 * 但用户会看到开关乱跳。这里用一个 JS 锁把所有开关一起挡到回调回来。 */
var mh_toggle_busy = false;

function initial(){
	show_banner(1);
	show_menu(5, 8, 5);
	show_footer();

	/* 面板链接跟随当前访问地址, 覆盖后端写死的 lan_ipaddr */
	E('mh_panel_url').innerHTML = panel_url();

	init_itoggle('mh_enable', on_mh_enable_toggle);
	mh_enable_state = mihomo_running() ? '1' : '0'; /* 启用绑服务状态, 不读 mh_enable */
	set_itoggle_value('mh_enable', mh_enable_state);
	init_itoggle('mh_autostart', on_mh_autostart_toggle);
	init_itoggle('mh_fakeip', on_mh_fakeip_toggle);
	mh_fakeip_state = radio_value('mh_fakeip');
	init_itoggle('mh_watchdog', on_mh_watchdog_toggle);
	mh_watchdog_state = radio_value('mh_watchdog');

	if (!login_safe())
		E('btn_apply').disabled = true;

	if (!mihomo_running())
		E('mh_state_hint').innerHTML = '（当前没有进程在跑）';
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
		alert('当前不是局域网/HTTPS 安全会话，不允许修改 Mihomo');
		return false;
	}
	if (mh_enable_state == '1'){
		if (trim_str(document.form.mh_sub_url.value) == ''){
			alert('已勾选“启用”，但订阅地址为空。\n没有配置 mihomo 起不来。');
			document.form.mh_sub_url.focus();
			return false;
		}
		var u = trim_str(document.form.mh_sub_url.value);
		if (u.indexOf('://') < 0){
			alert('订阅地址看起来不完整，需要带协议头，例如：\nhttps://example.com/link/xxxx?clash=3');
			document.form.mh_sub_url.focus();
			return false;
		}
	}
	return true;
}

/* mode: 'apply' 只保存并重启(用已有配置, 不联网)
         'update' 保存后重新拉订阅(联网, 慢, 会重建配置) */
function submit_form(mode){
	if (!validForm())
		return;

	if (mode == 'update'){
		if (!confirm('将重新下载订阅并重建配置。\n下载期间代理会短暂中断, 订阅较大时可能需要 10-30 秒。继续吗?'))
			return;
	}

	showLoading();

	document.form.mh_action.value = mode;
	document.form.action_mode.value = " Apply ";
	document.form.current_page.value = "Advanced_Mihomo_Content.asp";
	document.form.next_page.value = "";
	document.form.submit();
}

function applyRule(){
	submit_form('apply');
}

/* ===== 开关切换即生效 =====
 * 沿用仓库惯例: init_itoggle(id, callback) 在点击开关时回调。
 * 两个开关都立刻提交, 用 mh_toggle_target 告诉后端本次切的是哪一个,
 * 后端据此只做最小动作 (不弹 confirm, 开关切换是轻量操作)。 */
function on_mh_enable_toggle(){
	if (mh_toggle_busy) return;
	mh_enable_state = (mh_enable_state === '1') ? '0' : '1';
	toggle_submit('enable');
}

function on_mh_autostart_toggle(){
	if (mh_toggle_busy) return;
	toggle_submit('autostart');
}

function on_mh_fakeip_toggle(){
	if (mh_toggle_busy) return;
	mh_fakeip_state = (mh_fakeip_state === '1') ? '0' : '1';
	toggle_submit('fakeip');
}

function on_mh_watchdog_toggle(){
	if (mh_toggle_busy) return;
	mh_watchdog_state = (mh_watchdog_state === '1') ? '0' : '1';
	toggle_submit('watchdog');
}

/* 与 itoggle.js 保持一致地把 radio / fake checkbox / 滑块视觉还原到 v ('1'/'0') */
function set_itoggle_value(id, v){
	if (v === '1'){
		$j('#'+id+'_1').attr('checked','checked');
		$j('#'+id+'_0').removeAttr('checked');
		$j('#'+id+'_fake').attr('checked','checked').attr('value',1);
	}
	else{
		$j('#'+id+'_0').attr('checked','checked');
		$j('#'+id+'_1').removeAttr('checked');
		$j('#'+id+'_fake').removeAttr('checked').attr('value',0);
	}
	$j('#'+id+'_on_of label.itoggle').css('background-position', v === '1' ? '0% -27px' : '100% -27px');
}

function toggle_submit(target){
	if (!validForm()){
		/* 校验失败(如启用时订阅地址为空): 把开关和状态变量一起还原成切换前的值 */
		if (target === 'enable'){
			mh_enable_state = (mh_enable_state === '1') ? '0' : '1';
			set_itoggle_value('mh_enable', mh_enable_state);
		}
		else if (target === 'fakeip'){
			mh_fakeip_state = (mh_fakeip_state === '1') ? '0' : '1';
			set_itoggle_value('mh_fakeip', mh_fakeip_state);
		}
		else if (target === 'watchdog'){
			mh_watchdog_state = (mh_watchdog_state === '1') ? '0' : '1';
			set_itoggle_value('mh_watchdog', mh_watchdog_state);
		}
		else
			set_itoggle_value('mh_autostart', radio_value('mh_autostart') === '1' ? '0' : '1');
		mh_toggle_busy = false;
		return;
	}
	mh_toggle_busy = true;
	showLoading();
	mh_pending_target = target;
	document.form.mh_toggle_target.value = target;
	/* 启用开关不存 nvram: 把点击后的目标状态单独传给后端 */
	document.form.mh_toggle_state.value = (target === 'enable') ? mh_enable_state : (target === 'fakeip') ? mh_fakeip_state : (target === 'watchdog') ? mh_watchdog_state : '';
	document.form.mh_action.value = 'toggle';
	/* 确保上一次“保存脚本”失败留下的标记不会随开关切换再次触发写文件 */
	document.form.mh_sed_save.value = '0';
	document.form.action_mode.value = " Apply ";
	document.form.current_page.value = "Advanced_Mihomo_Content.asp";
	document.form.next_page.value = "";
	document.form.submit();
}

/* 保存后处理脚本: 先落盘, 有变动时后台会顺带重拉一次订阅 */
function save_sed(){
	if (!login_safe()){
		alert('当前不是局域网/HTTPS 安全会话，不允许修改 Mihomo');
		return;
	}
	var t = document.form.mh_sed_text;
	if (t.value.length > 8192){
		alert('脚本太长（' + t.value.length + ' 字节），上限 8192 字节。');
		return;
	}
	showLoading();
	document.form.mh_sed_save.value = '1';
	document.form.mh_action.value = 'apply';
	document.form.action_mode.value = " Apply ";
	document.form.current_page.value = "Advanced_Mihomo_Content.asp";
	document.form.next_page.value = "";
	document.form.submit();
}

function updateSub(){
	submit_form('update');
}

/* 由 Advanced_Mihomo_action.asp 回调 */
function mihomo_apply_done(ok, msg){
	hideLoading();
	if (ok){
		/* 保持 busy 到 reload, 别让这 200ms 窗口里再点一次 (reload 会重建页面,
		 * 锁随之归零); 否则会重复提交同向切换, 又撞一次锁。 */
		mh_pending_target = '';
		setTimeout(function(){ location.reload(); }, 200);
		return;
	}
	mh_toggle_busy = false;
	/* 失败: 开关回到真实状态, 再提示, 避免界面显示与服务不符 */
	if (mh_pending_target === 'enable'){
		mh_enable_state = (mh_enable_state === '1') ? '0' : '1';
		set_itoggle_value('mh_enable', mh_enable_state);
	}
	if (mh_pending_target === 'fakeip'){
		mh_fakeip_state = (mh_fakeip_state === '1') ? '0' : '1';
		set_itoggle_value('mh_fakeip', mh_fakeip_state);
	}
	if (mh_pending_target === 'watchdog'){
		mh_watchdog_state = (mh_watchdog_state === '1') ? '0' : '1';
		set_itoggle_value('mh_watchdog', mh_watchdog_state);
	}
	mh_pending_target = '';
	alert(msg);
}

function refresh_state(){
	location.reload();
}

/* 面板地址跟随当前访问地址: 后端 mihomo_panel_url_hook() 写死 nvram lan_ipaddr,
 * 从虚拟地址进来会显示 LAN IP。改用浏览器实际访问的主机名, 端口固定 9090
 * (mihomo external-controller), 不用 location.host 以免带上 Web UI 自己的 80。
 * 协议写死 http: mihomo 9090 只提供明文 HTTP, 跟随 location.protocol 会在
 * https 管理页下拼出 https://...:9090/ 导致面板打不开。
 * 后端 hook 保留作无 JS 兜底。 */
function panel_url(){
	var h = location.hostname;
	/* IPv6 字面地址在 location.hostname 里已带方括号, 仅在缺括号时补, 避免 [[...]] */
	if (h.indexOf(':') >= 0 && h.indexOf('[') < 0)
		h = '[' + h + ']';
	return 'http://' + h + ':9090/ui/';
}

function open_panel(){
	window.open(panel_url(), '_blank');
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

    <form method="post" name="form" id="ruleForm" action="/Advanced_Mihomo_action.asp" target="hidden_frame">

    <input type="hidden" name="current_page" value="Advanced_Mihomo_Content.asp">
    <input type="hidden" name="next_page" value="">
    <input type="hidden" name="next_host" value="">
    <input type="hidden" name="sid_list" value="MihomoConf;">
    <input type="hidden" name="group_id" value="">
    <input type="hidden" name="action_mode" value="">
    <input type="hidden" name="action_script" value="">
    <input type="hidden" name="mh_action" value="apply">
    <input type="hidden" name="mh_toggle_target" value="">
    <input type="hidden" name="mh_toggle_state" value="">
    <input type="hidden" name="mh_sed_save" value="0">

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
                            <h2 class="box_head round_top">Mihomo 代理内核</h2>
                            <div class="round_bottom">
                                <div class="row-fluid">
                                    <div id="tabMenu" class="submenuBlock"></div>
                                    <div class="alert alert-info" style="margin: 10px;">
                                        二进制: /usr/bin/mihomo（未压缩原版, squashfs 按需分页）&nbsp;|&nbsp;
                                        控制脚本: /usr/bin/mihomo-start&nbsp;|&nbsp;
                                        日志: /tmp/mihomo.log
                                    </div>

                                    <table width="100%" cellpadding="4" cellspacing="0" class="table">

                                        <tr>
                                            <th colspan="2" style="background-color: #E3E3E3;">开关</th>
                                        </tr>

                                        <tr>
                                            <th width="45%">启用 Mihomo</th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="mh_enable_on_of">
                                                        <input type="checkbox" id="mh_enable_fake" <% nvram_match_x("", "mh_enable", "1", "value=1 checked"); %><% nvram_match_x("", "mh_enable", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" value="1" name="mh_enable_ui" id="mh_enable_1" <% nvram_match_x("", "mh_enable", "1", "checked"); %>><#checkbox_Yes#>
                                                    <input type="radio" value="0" name="mh_enable_ui" id="mh_enable_0" <% nvram_match_x("", "mh_enable", "0", "checked"); %>><#checkbox_No#>
                                                </div>
                                                <span id="mh_state_hint" style="color: #999; margin-left: 8px;"></span>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th>开机自动启动</th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="mh_autostart_on_of">
                                                        <input type="checkbox" id="mh_autostart_fake" <% nvram_match_x("", "mh_autostart", "1", "value=1 checked"); %><% nvram_match_x("", "mh_autostart", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" value="1" name="mh_autostart" id="mh_autostart_1" <% nvram_match_x("", "mh_autostart", "1", "checked"); %>><#checkbox_Yes#>
                                                    <input type="radio" value="0" name="mh_autostart" id="mh_autostart_0" <% nvram_match_x("", "mh_autostart", "0", "checked"); %>><#checkbox_No#>
                                                </div>
                                                <span style="color: #999; margin-left: 8px;">开机后由 rc 调 mihomo-start autostart</span>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th>DNS fake-ip 模式<br><span style="font-weight: normal; color: #999;">默认关</span></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="mh_fakeip_on_of">
                                                        <input type="checkbox" id="mh_fakeip_fake" <% nvram_match_x("", "mh_fakeip", "1", "value=1 checked"); %><% nvram_match_x("", "mh_fakeip", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" value="1" name="mh_fakeip" id="mh_fakeip_1" <% nvram_match_x("", "mh_fakeip", "1", "checked"); %>><#checkbox_Yes#>
                                                    <input type="radio" value="0" name="mh_fakeip" id="mh_fakeip_0" <% nvram_match_x("", "mh_fakeip", "0", "checked"); %>><#checkbox_No#>
                                                </div>
                                                <span style="color: #999; margin-left: 8px;">开=客户端解析到 198.18.x.x 假 IP, 域名规则匹配最准; 切换开关即本地重建配置并热加载生效, 无需再点应用/更新订阅</span>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th>假死自动重启 (watchdog)<br><span style="font-weight: normal; color: #999;">默认关</span></th>
                                            <td>
                                                <div class="main_itoggle">
                                                    <div id="mh_watchdog_on_of">
                                                        <input type="checkbox" id="mh_watchdog_fake" <% nvram_match_x("", "mh_watchdog", "1", "value=1 checked"); %><% nvram_match_x("", "mh_watchdog", "0", "value=0"); %>>
                                                    </div>
                                                </div>
                                                <div style="position: absolute; margin-left: -10000px;">
                                                    <input type="radio" value="1" name="mh_watchdog" id="mh_watchdog_1" <% nvram_match_x("", "mh_watchdog", "1", "checked"); %>><#checkbox_Yes#>
                                                    <input type="radio" value="0" name="mh_watchdog" id="mh_watchdog_0" <% nvram_match_x("", "mh_watchdog", "0", "checked"); %>><#checkbox_No#>
                                                </div>
                                                <span style="color: #999; margin-left: 8px;">开=进程还在但控制面板 API 无响应时自动完整重启 (不重拉订阅); 每 30 秒探测、连续 4 次失败(约 2 分钟)才判定, 重启后宽限 90 秒; 进程不在时守护自动退出, 不会拉起服务</span>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th colspan="2" style="background-color: #E3E3E3;">配置</th>
                                        </tr>

                                        <tr>
                                            <th>订阅地址<br><span style="font-weight: normal; color: #999;">clash / mihomo 格式</span></th>
                                            <td>
                                                <input type="text" class="input" size="60" style="width: 92%;" maxlength="480" name="mh_sub_url" value="<% nvram_get_x("","mh_sub_url"); %>" placeholder="https://example.com/link/xxxxxxx?clash=3">
                                                <div style="margin-top: 6px;">
                                                    <input type="button" id="btn_update" class="btn" style="width: 150px; margin-right: 10px;" onclick="updateSub();" value="更新订阅"/>
                                                    <span style="color: #999;">改完地址点这里立即拉新配置；“应用”只保存不联网。</span>
                                                </div>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th>转发端口<br><span style="font-weight: normal; color: #999;">固定</span></th>
                                            <td>
                                                <code>7892</code> TCP REDIRECT ／ <code>7894</code> UDP TPROXY（透明代理，局域网设备走这个）
                                                &nbsp;|&nbsp; <code>7893</code> mixed（HTTP/SOCKS，给浏览器手动填）
                                                &nbsp;|&nbsp; <code>8053</code> 内置 DNS
                                            </td>
                                        </tr>

                                        <tr>
                                            <th>控制面板</th>
                                            <td>
                                                <span id="mh_panel_url"><% mihomo_panel_url(); %></span>
                                                <button class="btn btn-mini" type="button" style="margin-left: 12px;" onclick="open_panel();">在浏览器打开</button>
                                                <div style="color: #999; margin-top: 4px;">面板是 yacd，随 mihomo 一起编在固件里，不需要联网加载。</div>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th>订阅后处理<br><span style="font-weight: normal; color: #999;">my_sed.sh</span></th>
                                            <td>
                                                <div style="color: #999; margin-bottom: 6px;">
                                                    每次拉完订阅、在内置补丁之后自动跑一次；脚本里用 <code>$1</code> 拿配置文件路径（<code>/tmp/mihomo/config.yaml</code>）。
                                                </div>
                                                <textarea name="mh_sed_text" id="mh_sed_text" rows="10" wrap="off" spellcheck="false"
                                                          maxlength="8192" placeholder="# 例: 追加一条自定义分流规则&#10;#  sed -i '/^rules:/a\\  - DOMAIN-SUFFIX,example.com,PROXY' &quot;$1&quot;"
                                                          style="width: 96%; font-family: 'Courier New', monospace; font-size: 12px;"><% mihomo_sed_get(); %></textarea>
                                                <div style="margin-top: 6px;">
                                                    <button class="btn btn-mini btn-primary" type="button" onclick="save_sed();">保存脚本并生效</button>
                                                    <span style="margin-left: 8px; color: #999;">
                                                        保存即落盘（重启不丢），有改动会自动重拉一次订阅让改动立刻生效；清空后保存 = 关闭钩子。
                                                    </span>
                                                </div>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th colspan="2" style="background-color: #E3E3E3;">运行状态</th>
                                        </tr>

                                        <tr>
                                            <th>进程</th>
                                            <td>
                                                <% mihomo_status(); %>
                                                <button class="btn btn-mini" type="button" style="margin-left: 12px;" onclick="refresh_state();"><#CTL_refresh#></button>
                                            </td>
                                        </tr>

                                        <tr>
                                            <th>日志末尾 40 行</th>
                                            <td>
                                                <textarea rows="12" readonly="readonly" wrap="off" class="span12" style="font-family:'Courier New', Courier, mono; font-size:12px;"><% mihomo_log(); %></textarea>
                                            </td>
                                        </tr>

                                    </table>

                                    <table width="100%" cellpadding="4" cellspacing="0" class="table">
                                        <tr>
                                            <td style="border: 0 none;">
                                                <center>
                                                    <input type="button" id="btn_apply" class="btn btn-primary" style="width: 219px" onclick="applyRule();" value="<#CTL_apply#>"/>
                                                </center>
                                            </td>
                                        </tr>
                                    </table>

                                    <div class="alert" style="margin: 10px; background-color: #F7F7F9; border: 1px solid #E1E1E8;">
                                        <b>命令行速查（SSH 里直接用）</b>
<pre style="margin: 8px 0 0 0; font-size: 12px; line-height: 1.5;">mihomo-start update        拉订阅 + 重建配置 (运行中优先热加载不重启; 未运行只更新配置、保持关闭)
mihomo-start start         用现有配置启动
mihomo-start restart       重启 (不重新拉订阅)
mihomo-start stop          停止
mihomo-start status        看进程状态
mihomo-start fakeip on|off|status DNS fake-ip 模式开关 (on=假 IP, off=真实 IP)
mihomo-start watchdog on|off|status 假死自动重启开关 (on=API 无响应时完整重启, 不重拉订阅)
mihomo-start autostart     仅在 mh_autostart=1 时启动 (开机钩子调用)</pre>
                                        <div style="margin-top: 6px; color: #777;">
                                            订阅地址两处都认，<b>页面里的优先</b>：nvram <code>mh_sub_url</code> &gt; <code>/etc/storage/mihomo/sub_url.txt</code>。
                                            自定义 sed 钩子可直接在上面的文本框里改（存到 <code>/etc/storage/mihomo/my_sed.sh</code>，保存时自动落盘），
                                            每次拉完订阅、在内置补丁之后自动执行。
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

    <div id="footer"></div>

    </form>
</div>

</body>
</html>
