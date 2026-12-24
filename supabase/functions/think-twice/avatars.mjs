// Accept small, metadata-free JPEG portraits only. No original-photo upload endpoint.
export function validPortrait(value){
 if(typeof value!=='string'||value.length>48000||!/^data:image\/jpeg;base64,[A-Za-z0-9+/]+={0,2}$/.test(value))return false;
 let data;try{data=Uint8Array.from(atob(value.slice(23)),c=>c.charCodeAt(0));}catch{return false;}
 if(data.length<128||data.length>36000||data[0]!==255||data[1]!==216||data.at(-2)!==255||data.at(-1)!==217)return false;
 let at=2;while(at+7<data.length){if(data[at++]!==255)return false;while(data[at]===255)at++;const marker=data[at++];if(marker===218||marker===217)return false;if(marker===1||marker>=208&&marker<=215)continue;const n=data[at]*256+data[at+1];if(n<2||at+n>data.length)return false;if([192,193,194].includes(marker)){const h=data[at+3]*256+data[at+4],w=data[at+5]*256+data[at+6];return n>=8&&w===h&&w>=64&&w<=256;}at+=n;}return false;
}
export function avatarPayload(data){
 const s=data.avatar_style??{preset:0,colour:0};if(!s||Array.isArray(s)||typeof s!=='object'||!Number.isInteger(s.preset)||s.preset<0||s.preset>7||!Number.isInteger(s.colour)||s.colour<0||s.colour>5)return null;
 const style={preset:s.preset,colour:s.colour};for(const [key,max]of Object.entries({skin:8,hair:8,wig:4,glasses:3,hat:4,earrings:3})){if(s[key]===undefined)continue;if(!Number.isInteger(s[key])||s[key]<0||s[key]>max)return null;style[key]=s[key];}
 const image=data.avatar_image??null;if(image!==null&&!validPortrait(image))return null;
 return {avatar_style:style,avatar_image:image};
}
