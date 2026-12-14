import { assemble } from './crowd.js'

const $ = selector => document.querySelector(selector)
const root = document.documentElement.dataset.base + '/cloud/'
const form = $('#interest-form')
const submit = form.querySelector('[type=submit]')
const another = $('#another')
const image = $('#captcha')
const digits = $('#digits')
const feedback = $('#feedback')
let challenge, imageURL, busy=false

function request(path, options) {
  return fetch(root+path, {credentials:'omit',cache:'no-store',redirect:'error',
    signal:AbortSignal.timeout(12000), ...options})
}
function clear() {
  challenge=null
  submit.disabled=true
  image.hidden=true
  image.removeAttribute('src')
  if (imageURL) URL.revokeObjectURL(imageURL)
  imageURL=null
  digits.value=''
}
async function refresh(message='') {
  if (busy) return
  busy=true
  another.disabled=true
  clear()
  feedback.textContent=message || 'Loading number…'
  try {
    const response=await request('challenge')
    const id=response.headers.get('X-Challenge-ID')
    const token=response.headers.get('X-CSRF-Token')
    if (response.status===429) {
      feedback.textContent='Please wait a moment, then request a new number.'
      return
    }
    if (!response.ok || !id || !token || !response.headers.get('Content-Type')?.startsWith('image/gif')) {
      throw Error('Challenge unavailable')
    }
    imageURL=URL.createObjectURL(await response.blob())
    image.src=imageURL
    await image.decode()
    image.hidden=false
    challenge={'X-Challenge-ID':id,'X-CSRF-Token':token}
    submit.disabled=false
    feedback.textContent=message
  } catch {
    clear()
    feedback.textContent='Couldn’t load the challenge. Try “New number”.'
  } finally {
    busy=false
    another.disabled=false
  }
}
another.onclick=async()=>{await refresh(); digits.focus()}
form.onsubmit=async event=>{
  event.preventDefault()
  if (!challenge || busy) return
  busy=true
  submit.disabled=true
  another.disabled=true
  feedback.textContent='Checking…'
  try {
    const response=await request('interest',{method:'POST',headers:{
      'Content-Type':'application/json', ...challenge
    },body:JSON.stringify({captcha:digits.value})})
    if (response.ok && (await response.json()).ok===true) {
      clear()
      form.hidden=true
      $('#thanks').hidden=false
      $('#thanks').focus()
      return
    }
    if ([400,403,410].includes(response.status)) {
      busy=false
      await refresh('That number didn’t match or expired. Try this one.')
      digits.focus()
      return
    }
    if (response.status===429) {
      feedback.textContent='Please wait a moment, then request a new number.'
    } else throw Error('Submission unavailable')
  } catch {
    feedback.textContent='We couldn’t confirm your response. Request a new number to try again.'
  } finally {
    if (submit.disabled) clear()
    busy=false
    another.disabled=false
  }
}
refresh()
assemble()
