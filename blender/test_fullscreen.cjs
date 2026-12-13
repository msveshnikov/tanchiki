// Run after exporting, so the test exercises the actual HTML sent to the phone.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const page = fs.readFileSync('build/web/index.html', 'utf8');
const script = Array.from(page.matchAll(/<script>([\s\S]*?)<\/script>/g))
    .map(m => m[1]).find(s => s.includes('requestFullscreen'));
assert.ok(script && page.includes('viewport-fit=cover'));

function mockPhone({desktop=false, rejectFirst=false, rejectLock=false}={}) {
    const calls = [];
    const elements = {};
    const landscape = new EventTarget();
    const orientation = new EventTarget();
    const document = new EventTarget();
    document.createElement = () => Object.assign(new EventTarget(), {appendChild() {}});
    document.body = {appendChild(el) { elements[el.id]=el; }};
    document.documentElement = {
        async requestFullscreen(options) {
            assert.equal(options.navigationUI,'hide');
            calls.push('fullscreen');
            if (rejectFirst && calls.length===1) throw Error('gesture required');
            document.fullscreenElement=this;
            document.dispatchEvent(new Event('fullscreenchange'));
        }
    };
    orientation.lock = async mode => {
        assert.ok(document.fullscreenElement);
        calls.push(mode);
        if (rejectLock) throw Error('lock unsupported');
    };
    vm.runInNewContext(script, {
        document,screen:{orientation},
        matchMedia:query=>query.includes('coarse') ? {matches:!desktop} : landscape
    });
    document.dispatchEvent(new Event('DOMContentLoaded'));
    return {
        calls,elements,
        tap:()=>document.dispatchEvent(Object.assign(new Event('touchend'),{touches:[]})),
        rotate:()=> {
            orientation.type='landscape-primary';
            orientation.dispatchEvent(new Event('change'));
            landscape.matches=true;
            landscape.dispatchEvent(Object.assign(new Event('change'),{matches:true}));
        },
        exit:()=> {
            document.fullscreenElement=null;
            document.dispatchEvent(new Event('fullscreenchange'));
        }
    };
}

const settle = () => new Promise(resolve=>setImmediate(resolve));
(async () => {
    const auto=mockPhone();
    auto.rotate();
    assert.deepEqual(auto.calls,['fullscreen']); // synchronous request, no double invocation
    await settle();
    assert.deepEqual(auto.calls,['fullscreen','landscape']);
    assert.ok(auto.elements['expand-game'].hidden);
    auto.exit();
    auto.tap();
    assert.equal(auto.calls.length,2);
    assert.ok(!auto.elements['expand-game'].hidden);
    auto.elements['expand-game'].dispatchEvent(new Event('click'));
    await settle();
    assert.equal(auto.calls.length,4);

    const blocked=mockPhone({rejectFirst:true});
    blocked.rotate();
    await settle();
    assert.ok(!blocked.elements['expand-game'].hidden);
    blocked.tap();
    await settle();
    assert.deepEqual(blocked.calls,['fullscreen','fullscreen','landscape']);

    const portrait=mockPhone({rejectLock:true});
    portrait.tap();
    await settle();
    portrait.rotate();
    assert.deepEqual(portrait.calls,['fullscreen','landscape']);
    const desktop=mockPhone({desktop:true});
    desktop.rotate();
    desktop.tap();
    assert.deepEqual(desktop.calls,[]);
    assert.deepEqual(desktop.elements,{});
    console.log('PASS: rotation, gesture retry, orientation lock fallback, exit, re-entry and desktop');
})().catch(err=>{console.error(err); process.exitCode=1;});
