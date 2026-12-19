(function(){
var keys=["platform","lang","theme","state"],grid=document.getElementById("grid"),items=[].slice.call(grid.children),
count=document.getElementById("count"),none=document.getElementById("none");
function apply(){
var want={};keys.forEach(function(k){want[k]=document.getElementById("f-"+k).value});
var shown=0;items.forEach(function(li){
var ok=keys.every(function(k){return want[k]===""||li.dataset[k]===want[k]});
li.hidden=!ok;if(ok)shown++;});
count.textContent=shown+" of "+items.length+" screenshots";none.hidden=shown!==0;
try{var q=new URLSearchParams();keys.forEach(function(k){if(want[k])q.set(k,want[k])});
history.replaceState(null,"",q.toString()?"?"+q:location.pathname)}catch(e){}}
try{var p=new URLSearchParams(location.search);keys.forEach(function(k){var v=p.get(k),s=document.getElementById("f-"+k);
if(v&&s.querySelector('option[value="'+v.replace(/"/g,"")+'"]'))s.value=v})}catch(e){}
keys.forEach(function(k){document.getElementById("f-"+k).addEventListener("change",apply)});
apply();
})();
