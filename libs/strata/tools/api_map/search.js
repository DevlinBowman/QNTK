// Filter the pre-rendered map and directory in place. Every entry also works offline without script.
const field = document.querySelector('#search')
const tasks = [...document.querySelectorAll('.item')]
const modules = [...document.querySelectorAll('.module')]
const index = new Map()
function matches(element, words) {
  if (!index.has(element)) index.set(element, element.textContent.toLowerCase())
  return words.every(word => index.get(element).includes(word))
}
function update() {
  const words = field.value.trim().toLowerCase()
    .replace(/\b(?:(?:strata|qntk|q)\.std|s)\./g,'std.').split(/\s+/).filter(Boolean)
  let count = 0
  let calls = 0
  for (const row of tasks) {
    row.hidden = !matches(row, words)
    if (!row.hidden) count++
  }
  for (const group of modules) {
    const all = matches(group.querySelector('summary'), words)
    let found = 0
    for (const call of group.querySelectorAll('.call')) {
      call.hidden = !all && !matches(call, words)
      if (!call.hidden) found++
    }
    calls += found
    group.hidden = !found
    group.open = words.length > 0 && found > 0
  }
  for (const section of document.querySelectorAll('section')) {
    section.hidden = !section.querySelector('details:not([hidden])')
    document.querySelector('aside a[href="#'+section.id+'"]').hidden = section.hidden
  }
  document.querySelector('#empty').hidden = count + calls > 0
  document.querySelector('output').textContent = count+' tasks · '+calls+' calls'
}
function search() {
  update()
  const top = document.querySelector('header').offsetHeight
  if (window.scrollY > top) window.scrollTo(0, top)
}
field.addEventListener('input', search)
document.querySelector('#clear').addEventListener('click', () => {
  field.value = ''
  search()
  field.focus()
})
update()
