// 이 인물의 이름. 메쉬, 뿌리 노드, 내보내는 파일 이름이 여기서 나온다. 화면의 글은 index.html에 있다.
export const NAME = 'Base'; // 메쉬와 재질: Base_Head, Base_Skin, …
export const ROOT = 'npc_base'; // 맨 위 노드와 파일
export const FILE = `${ROOT}.glb`;
export const TOON_FILE = `${ROOT}_toon.glb`;
/** 표정(Smile · Blink)이 있는 메쉬 */
export const FACES = [`${NAME}_Head`];
