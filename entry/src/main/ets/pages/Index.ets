import { CInterpreter } from '../common/CInterpreter';
import { Examples, Example } from '../common/Examples';
import { HighlightLine, HighlightToken, HighlightPalette, SyntaxHighlighter } from '../common/SyntaxHighlighter';
import { CheckIssue, CheckResult, CodeChecker } from '../common/CodeChecker';
import { AutoComplete, CompletionResult } from '../common/AutoComplete';

// 一个编辑文档（标签页）：名称 + 代码
class CppDoc {
  name: string;
  code: string;
  constructor(name: string, code: string) {
    this.name = name;
    this.code = code;
  }
}

@Entry
@Component
struct Index {
  @State code: string = '';
  @State output: string = '';
  @State hasError: boolean = false;
  @State currentExample: number = 0;
  @State showHelp: boolean = false;
  @State runtimeMs: number = 0;
  @State fontSize: number = 14;
  @State dark: boolean = false;
  @State autoPair: boolean = true;
  @State cursor: number = 0;
  @State cursorLine: number = 1;
  @State cursorCol: number = 1;
  @State panelMode: number = 0; // 0 = 输出, 1 = 问题
  @State issues: CheckIssue[] = [];
  @State suggestions: string[] = [];
  @State showSuggestions: boolean = false;
  @State lines: HighlightLine[] = [];
  @State showFind: boolean = false;
  @State findText: string = '';
  @State replaceText: string = '';
  @State statusText: string = '就绪';
  @State docs: CppDoc[] = [];
  @State activeDoc: number = 0;
  @State stdinText: string = '';
  @State showStdin: boolean = false;
  private examples: Example[] = [];
  private docSeq: number = 1;

  aboutToAppear(): void {
    this.examples = Examples.all();
    const first: CppDoc = new CppDoc('main.c', this.blankCode());
    this.docs = [first];
    this.activeDoc = 0;
    this.code = first.code;
    this.currentExample = -1;
    this.output = '点击「运行」解释执行程序\n点击「检查」做静态错误分析\n用「新建」开一个空白 .c，用「标准输入」给 scanf 喂数据';
    try {
      this.refreshAll();
    } catch (e) {
      this.lines = [];
      this.suggestions = [];
      this.statusText = '初始化辅助功能失败，已切换安全模式';
    }
  }

  private blankCode(): string {
    return '#include <stdio.h>\n\nint main() {\n    \n    return 0;\n}\n';
  }

  /** 把当前编辑器里的代码同步回活动文档 */
  private saveActiveDoc(): void {
    if (this.activeDoc >= 0 && this.activeDoc < this.docs.length) {
      this.docs[this.activeDoc].code = this.code;
    }
  }

  private newDoc(): void {
    this.saveActiveDoc();
    const name: string = 'untitled' + this.docSeq + '.c';
    this.docSeq++;
    const doc: CppDoc = new CppDoc(name, this.blankCode());
    const list: CppDoc[] = this.docs.slice();
    list.push(doc);
    this.docs = list;
    this.activeDoc = list.length - 1;
    this.code = doc.code;
    this.cursor = 0;
    this.currentExample = -1;
    this.issues = [];
    this.output = '已新建空白文档: ' + name + '\n可直接编辑，或用下方「示例程序」载入代码';
    this.hasError = false;
    this.panelMode = 0;
    this.refreshAll();
    this.statusText = '新建 ' + name;
  }

  private switchDoc(idx: number): void {
    if (idx < 0 || idx >= this.docs.length || idx === this.activeDoc) {
      return;
    }
    this.saveActiveDoc();
    this.activeDoc = idx;
    this.code = this.docs[idx].code;
    this.cursor = 0;
    this.issues = [];
    this.hasError = false;
    this.output = '已切换到: ' + this.docs[idx].name;
    this.refreshAll();
    this.statusText = '文档 ' + (idx + 1) + '/' + this.docs.length;
  }

  private closeDoc(idx: number): void {
    if (this.docs.length <= 1) {
      this.statusText = '至少保留一个文档';
      return;
    }
    this.saveActiveDoc();
    const removedName: string = this.docs[idx].name;
    const list: CppDoc[] = [];
    for (let i = 0; i < this.docs.length; i++) {
      if (i !== idx) {
        list.push(this.docs[i]);
      }
    }
    this.docs = list;
    if (idx < this.activeDoc) {
      this.activeDoc--;
    } else if (idx === this.activeDoc) {
      this.activeDoc = this.activeDoc >= list.length ? list.length - 1 : this.activeDoc;
    }
    this.code = this.docs[this.activeDoc].code;
    this.cursor = 0;
    this.issues = [];
    this.output = '已关闭: ' + removedName;
    this.refreshAll();
    this.statusText = '文档 ' + (this.activeDoc + 1) + '/' + this.docs.length;
  }

  private c(key: string): string {
    if (this.dark) {
      if (key === 'page') { return '#1E1E1E'; }
      if (key === 'panel') { return '#252526'; }
      if (key === 'editor') { return '#1E1E1E'; }
      if (key === 'preview') { return '#1A1A1A'; }
      if (key === 'border') { return '#3C3C3C'; }
      if (key === 'text') { return '#EEFFFF'; }
      if (key === 'muted') { return '#8B98A5'; }
      if (key === 'title') { return '#FFFFFF'; }
      if (key === 'button') { return '#333842'; }
      if (key === 'buttonText') { return '#D8E0EA'; }
      if (key === 'error') { return '#FF6B6B'; }
      if (key === 'ok') { return '#9CDCFE'; }
      return '#EEFFFF';
    }
    if (key === 'page') { return '#EEF1F6'; }
    if (key === 'panel') { return '#FFFFFF'; }
    if (key === 'editor') { return '#FBFBFD'; }
    if (key === 'preview') { return '#FAFBFD'; }
    if (key === 'border') { return '#D5DCE6'; }
    if (key === 'text') { return '#1A1A1A'; }
    if (key === 'muted') { return '#8A929E'; }
    if (key === 'title') { return '#1a1a1a'; }
    if (key === 'button') { return '#E8ECF2'; }
    if (key === 'buttonText') { return '#334466'; }
    if (key === 'error') { return '#C62828'; }
    if (key === 'ok') { return '#1B5E20'; }
    return '#1A1A1A';
  }

  private palette(): HighlightPalette {
    if (this.dark) {
      return HighlightPalette.dark();
    }
    return HighlightPalette.light();
  }

  private errorLines(): number[] {
    const arr: number[] = [];
    for (let i = 0; i < this.issues.length; i++) {
      if (this.issues[i].level === 0 && arr.indexOf(this.issues[i].line) < 0) {
        arr.push(this.issues[i].line);
      }
    }
    return arr;
  }

  private refreshHighlight(): void {
    this.lines = SyntaxHighlighter.highlight(this.code, this.palette(), this.errorLines());
  }

  private refreshSuggestions(): void {
    const prefix: string = AutoComplete.currentPrefix(this.code, this.cursor);
    if (!this.showSuggestions && prefix.length === 0) {
      this.suggestions = [];
      return;
    }
    this.suggestions = AutoComplete.suggestions(this.code, prefix, 7);
  }

  private refreshAll(): void {
    this.refreshHighlight();
    this.refreshSuggestions();
    this.updatePosition();
  }

  private updatePosition(): void {
    const c: number = this.cursor > this.code.length ? this.code.length : this.cursor;
    let line: number = 1;
    let lastBreak: number = -1;
    for (let i = 0; i < c; i++) {
      if (this.code.charAt(i) === '\n') {
        line++;
        lastBreak = i;
      }
    }
    this.cursorLine = line;
    this.cursorCol = c - lastBreak;
  }

  private onTextChanged(value: string): void {
    const oldText: string = this.code;
    let next: string = value;
    let pos: number = this.cursor;

    const r: CompletionResult = AutoComplete.onInput(oldText, value, this.cursor, this.autoPair);
    next = r.text;
    pos = r.cursor;

    this.code = next;
    this.cursor = pos > next.length ? next.length : pos;
    this.refreshAll();
  }

  private applyWord(word: string): void {
    const r: CompletionResult = AutoComplete.applyWord(this.code, this.cursor, word);
    this.code = r.text;
    this.cursor = r.cursor;
    this.showSuggestions = false;
    this.refreshAll();
  }

  private findNext(): void {
    if (this.findText.length === 0) {
      this.statusText = '请先输入查找内容';
      return;
    }
    let idx: number = this.code.indexOf(this.findText, this.cursor);
    if (idx < 0) {
      idx = this.code.indexOf(this.findText, 0);
    }
    if (idx < 0) {
      this.statusText = '没有找到匹配';
      return;
    }
    this.cursor = idx;
    this.updatePosition();
    this.statusText = '已找到「' + this.findText + '」';
  }

  private replaceOne(): void {
    if (this.findText.length === 0) {
      this.statusText = '请先输入查找内容';
      return;
    }
    let idx: number = this.code.indexOf(this.findText, this.cursor);
    if (idx < 0) {
      idx = this.code.indexOf(this.findText, 0);
    }
    if (idx < 0) {
      this.statusText = '没有找到匹配';
      return;
    }
    this.code = this.code.substring(0, idx) + this.replaceText + this.code.substring(idx + this.findText.length);
    this.cursor = idx + this.replaceText.length;
    this.refreshAll();
    this.statusText = '已替换 1 处';
  }

  private replaceAll(): void {
    if (this.findText.length === 0) {
      this.statusText = '请先输入查找内容';
      return;
    }
    const parts: string[] = this.code.split(this.findText);
    const count: number = parts.length - 1;
    if (count <= 0) {
      this.statusText = '没有找到匹配';
      return;
    }
    this.code = parts.join(this.replaceText);
    this.cursor = this.code.length;
    this.refreshAll();
    this.statusText = '已替换 ' + count + ' 处';
  }

  private changeFontSize(delta: number): void {
    let n: number = this.fontSize + delta;
    if (n < 10) { n = 10; }
    if (n > 24) { n = 24; }
    this.fontSize = n;
    this.statusText = '字号 ' + n;
  }

  private toggleTheme(): void {
    this.dark = !this.dark;
    this.refreshHighlight();
    this.statusText = this.dark ? '深色主题' : '浅色主题';
  }

  private runCode(): void {
    const t0: number = Date.now();
    try {
      const interp: CInterpreter = new CInterpreter();
      interp.setInput(this.stdinText);
      const result: string = interp.run(this.code);
      let shown: string = result.length > 0 ? result : '(程序没有产生输出)';
      if (this.stdinText.length > 0) {
        shown += '\n— 标准输入已注入 ' + this.stdinText.length + ' 字符 —';
      }
      this.output = shown;
      this.hasError = false;
      this.panelMode = 0;
      this.statusText = '运行完成';
    } catch (e) {
      const msg: string = e instanceof Error ? e.message : String(e);
      this.output = '运行错误:\n' + msg;
      this.hasError = true;
      this.panelMode = 0;
      this.statusText = '运行出错';
    }
    this.runtimeMs = Date.now() - t0;
  }

  private checkCode(): void {
    const result: CheckResult = CodeChecker.check(this.code);
    this.issues = result.issues;
    this.output = CodeChecker.format(result);
    this.hasError = result.errorCount > 0;
    this.panelMode = 1;
    this.refreshHighlight();
    this.statusText = '检查完成: ' + result.errorCount + ' 错误 / ' + result.warningCount + ' 警告';
  }

  private clearOutput(): void {
    this.output = '';
    this.hasError = false;
    this.statusText = '输出已清空';
  }

  private loadExample(idx: number): void {
    this.currentExample = idx;
    if (idx >= 0 && idx < this.examples.length) {
      this.code = this.examples[idx].code;
      this.saveActiveDoc();
      this.cursor = 0;
      this.output = '已载入示例: ' + this.examples[idx].title + '\n点击「运行」查看结果';
      this.issues = [];
      this.hasError = false;
      this.refreshAll();
    }
  }

  private gotoIssue(it: CheckIssue): void {
    let pos: number = 0;
    let line: number = 1;
    while (line < it.line && pos < this.code.length) {
      if (this.code.charAt(pos) === '\n') {
        line++;
      }
      pos++;
    }
    pos += it.column - 1;
    if (pos > this.code.length) {
      pos = this.code.length;
    }
    this.cursor = pos;
    this.updatePosition();
    this.statusText = '已定位到第 ' + it.line + ' 行';
  }

  build() {
    Column() {
      // 标题栏
      Row() {
        Column() {
          Text('KaihongCpp')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.c('title'))
          Text('开鸿本地 C 语言 IDE · v1.2.0')
            .fontSize(10)
            .fontColor(this.c('muted'))
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Button('A-')
          .fontSize(13).height(30).padding({ left: 8, right: 8 })
          .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
          .onClick(() => this.changeFontSize(-1))
        Button('A+')
          .fontSize(13).height(30).padding({ left: 8, right: 8 })
          .margin({ left: 4 })
          .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
          .onClick(() => this.changeFontSize(1))
        Button(this.dark ? '浅色' : '深色')
          .fontSize(12).height(30).padding({ left: 8, right: 8 })
          .margin({ left: 4 })
          .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
          .onClick(() => this.toggleTheme())
        Button(this.autoPair ? '配对:开' : '配对:关')
          .fontSize(12).height(30).padding({ left: 8, right: 8 })
          .margin({ left: 4 })
          .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
          .onClick(() => { this.autoPair = !this.autoPair; })
        Button('查找')
          .fontSize(12).height(30).padding({ left: 9, right: 9 })
          .margin({ left: 4 })
          .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
          .onClick(() => { this.showFind = !this.showFind; })
        Button(this.showStdin ? '输入:开' : '输入:关')
          .fontSize(12).height(30).padding({ left: 9, right: 9 })
          .margin({ left: 4 })
          .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
          .onClick(() => { this.showStdin = !this.showStdin; })
        Button('检查')
          .fontSize(13).height(30).padding({ left: 12, right: 12 })
          .margin({ left: 4 })
          .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
          .onClick(() => this.checkCode())
        Button('运行')
          .fontSize(13).fontWeight(FontWeight.Bold).height(30)
          .padding({ left: 14, right: 14 }).margin({ left: 4 })
          .backgroundColor('#2E7CF6').fontColor('#FFFFFF')
          .onClick(() => this.runCode())
      }
      .width('100%')
      .height(54)
      .padding({ left: 14, right: 14 })
      .backgroundColor(this.c('panel'))
      .alignItems(VerticalAlign.Center)

      // 文档标签栏
      Column() {
        Row() {
          Text('文档')
            .fontSize(12).fontWeight(FontWeight.Bold)
            .fontColor(this.c('buttonText')).margin({ right: 8 })
          Scroll() {
            Row() {
              ForEach(this.docs, (doc: CppDoc, idx: number) => {
                Row() {
                  Button(doc.name)
                    .fontSize(11).height(26).padding({ left: 8, right: 8 })
                    .backgroundColor(idx === this.activeDoc ? '#2E7CF6' : this.c('button'))
                    .fontColor(idx === this.activeDoc ? '#FFFFFF' : this.c('buttonText'))
                    .onClick(() => this.switchDoc(idx))
                  if (this.docs.length > 1) {
                    Button('x')
                      .fontSize(11).height(26).width(24).padding({ left: 0, right: 0 })
                      .margin({ left: 2, right: 6 })
                      .backgroundColor(this.c('button')).fontColor(this.c('muted'))
                      .onClick(() => this.closeDoc(idx))
                  }
                }
              }, (doc: CppDoc) => doc.name)
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .layoutWeight(1)
          Button('+ 新建')
            .fontSize(11).height(26).padding({ left: 9, right: 9 }).margin({ left: 6 })
            .backgroundColor('#2E7CF6').fontColor('#FFFFFF')
            .onClick(() => this.newDoc())
        }
        .width('100%')
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 6, bottom: 4 })
      .alignItems(HorizontalAlign.Start)
      .backgroundColor(this.c('page'))

      // 示例程序栏
      Column() {
        Text('示例程序')
          .fontSize(12).fontWeight(FontWeight.Bold)
          .fontColor(this.c('buttonText')).margin({ bottom: 6 })
        Scroll() {
          Row() {
            ForEach(this.examples, (ex: Example, idx: number) => {
              Button(ex.title)
                .fontSize(11).height(28).padding({ left: 9, right: 9 }).margin({ right: 6 })
                .backgroundColor(idx === this.currentExample ? '#2E7CF6' : this.c('button'))
                .fontColor(idx === this.currentExample ? '#FFFFFF' : this.c('buttonText'))
                .onClick(() => this.loadExample(idx))
            }, (ex: Example) => ex.title)
          }
        }
        .scrollable(ScrollDirection.Horizontal)
        .width('100%')
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 2, bottom: 6 })
      .alignItems(HorizontalAlign.Start)
      .backgroundColor(this.c('page'))

      // 主工作区
      Row() {
        // 左：编辑器
        Column() {
          Row() {
            Text('代码编辑器')
              .fontSize(12).fontWeight(FontWeight.Bold).fontColor(this.c('buttonText'))
            Blank()
            Text('行 ' + this.cursorLine + '，列 ' + this.cursorCol)
              .fontSize(11).fontColor(this.c('muted'))
          }
          .width('100%').height(22).margin({ bottom: 4 })

          TextArea({ text: this.code, placeholder: '在这里输入 C 代码...' })
            .fontSize(this.fontSize)
            .fontFamily('monospace')
            .fontColor(this.c('text'))
            .backgroundColor(this.c('editor'))
            .border({ width: 1, color: this.c('border') })
            .width('100%')
            .layoutWeight(1)
            .padding(8)
            .onChange((value: string) => this.onTextChanged(value))
            .onTextSelectionChange((start: number, end: number) => {
              this.cursor = end;
              this.updatePosition();
              this.refreshSuggestions();
            })

          // 候选补全栏
          Row() {
            Text('补全')
              .fontSize(11).fontColor(this.c('muted')).margin({ right: 6 })
            Button('词表')
              .fontSize(11).height(24).padding({ left: 7, right: 7 }).margin({ right: 6 })
              .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
              .onClick(() => {
                this.showSuggestions = !this.showSuggestions;
                this.refreshSuggestions();
              })
            Scroll() {
              Row() {
                ForEach(this.suggestions, (word: string) => {
                  Button(word)
                    .fontSize(11).height(24).padding({ left: 8, right: 8 }).margin({ right: 4 })
                    .backgroundColor('#2E7CF6').fontColor('#FFFFFF')
                    .onClick(() => this.applyWord(word))
                }, (word: string) => word)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .layoutWeight(1)
          }
          .width('100%')
          .height(30)
          .margin({ top: 4 })

          if (this.showFind) {
            Column() {
              Row() {
                TextInput({ placeholder: '查找', text: this.findText })
                  .fontSize(12).height(26).layoutWeight(1)
                  .backgroundColor(this.c('editor')).fontColor(this.c('text'))
                  .onChange((v: string) => { this.findText = v; })
                Button('下一个')
                  .fontSize(11).height(26).padding({ left: 8, right: 8 }).margin({ left: 5 })
                  .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
                  .onClick(() => this.findNext())
              }
              .width('100%')
              Row() {
                TextInput({ placeholder: '替换为', text: this.replaceText })
                  .fontSize(12).height(26).layoutWeight(1)
                  .backgroundColor(this.c('editor')).fontColor(this.c('text'))
                  .onChange((v: string) => { this.replaceText = v; })
                Button('替换')
                  .fontSize(11).height(26).padding({ left: 8, right: 8 }).margin({ left: 5 })
                  .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
                  .onClick(() => this.replaceOne())
                Button('全部')
                  .fontSize(11).height(26).padding({ left: 8, right: 8 }).margin({ left: 5 })
                  .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
                  .onClick(() => this.replaceAll())
              }
              .width('100%')
              .margin({ top: 4 })
            }
            .width('100%')
            .margin({ top: 4 })
          }

          if (this.showStdin) {
            Column() {
              Row() {
                Text('标准输入（scanf/getchar 从这里读取，空格或换行分隔）')
                  .fontSize(11).fontColor(this.c('muted'))
                Blank()
                Button('清空')
                  .fontSize(10).height(22).padding({ left: 6, right: 6 })
                  .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
                  .onClick(() => { this.stdinText = ''; })
              }
              .width('100%').height(24)
              TextArea({ text: this.stdinText, placeholder: '例如: 10 20 或 每行一个值' })
                .fontSize(this.fontSize - 2).fontFamily('monospace')
                .fontColor(this.c('text')).backgroundColor(this.c('editor'))
                .border({ width: 1, color: this.c('border') })
                .width('100%').height(64).padding(6)
                .onChange((v: string) => { this.stdinText = v; })
            }
            .width('100%')
            .margin({ top: 4 })
          }
        }
        .layoutWeight(1)
        .padding(10)
        .backgroundColor(this.c('panel'))
        .margin({ right: 5 })

        // 右：高亮预览 + 诊断
        Column() {
          Row() {
            Button('彩色预览')
              .fontSize(11).height(26).padding({ left: 9, right: 9 })
              .backgroundColor(this.panelMode === 2 ? '#2E7CF6' : this.c('button'))
              .fontColor(this.panelMode === 2 ? '#FFFFFF' : this.c('buttonText'))
              .onClick(() => { this.panelMode = 2; })
            Button('输出 / 问题')
              .fontSize(11).height(26).padding({ left: 9, right: 9 }).margin({ left: 5 })
              .backgroundColor(this.panelMode === 0 || this.panelMode === 1 ? '#2E7CF6' : this.c('button'))
              .fontColor('#FFFFFF')
              .onClick(() => { this.panelMode = 0; })
            Blank()
            Text(this.statusText)
              .fontSize(10).fontColor(this.c('muted'))
          }
          .width('100%').height(28).margin({ bottom: 4 })

          if (this.panelMode === 2) {
            Scroll() {
              Column() {
                ForEach(this.lines, (line: HighlightLine) => {
                  Row() {
                    Text(line.number.toString())
                      .fontSize(this.fontSize - 2)
                      .fontFamily('monospace')
                      .fontColor(this.c('muted'))
                      .width(34)
                      .textAlign(TextAlign.End)
                      .margin({ right: 6 })
                    Row() {
                      ForEach(line.tokens, (tok: HighlightToken, idx: number) => {
                        Text(tok.text.length > 0 ? tok.text : ' ')
                          .fontSize(this.fontSize)
                          .fontFamily('monospace')
                          .fontColor(tok.color)
                          .fontWeight(tok.bold ? FontWeight.Bold : FontWeight.Normal)
                      }, (tok: HighlightToken, idx: number) => idx.toString())
                    }
                    .layoutWeight(1)
                  }
                  .width('100%')
                  .padding({ left: 4, right: 4 })
                  .backgroundColor(line.errorLine ? this.palette().errorBg : this.c('preview'))
                }, (line: HighlightLine) => line.number.toString())
              }
              .width('100%')
            }
            .width('100%')
            .layoutWeight(1)
            .backgroundColor(this.c('preview'))
            .border({ width: 1, color: this.c('border') })
          } else {
            Column() {
              Row() {
                Button('运行输出')
                  .fontSize(11).height(24).padding({ left: 8, right: 8 })
                  .backgroundColor(this.panelMode === 0 ? '#2E7CF6' : this.c('button'))
                  .fontColor(this.panelMode === 0 ? '#FFFFFF' : this.c('buttonText'))
                  .onClick(() => { this.panelMode = 0; })
                Button('问题列表 ' + this.issues.length)
                  .fontSize(11).height(24).padding({ left: 8, right: 8 }).margin({ left: 5 })
                  .backgroundColor(this.panelMode === 1 ? '#2E7CF6' : this.c('button'))
                  .fontColor(this.panelMode === 1 ? '#FFFFFF' : this.c('buttonText'))
                  .onClick(() => { this.panelMode = 1; })
                Blank()
                Button('清空')
                  .fontSize(11).height(24).padding({ left: 8, right: 8 })
                  .backgroundColor(this.c('button')).fontColor(this.c('buttonText'))
                  .onClick(() => this.clearOutput())
              }
              .width('100%').height(28).margin({ bottom: 4 })

              Scroll() {
                if (this.panelMode === 1) {
                  Column() {
                    ForEach(this.issues, (it: CheckIssue) => {
                      Column() {
                        Text((it.level === 0 ? '[错误] ' : '[警告] ') + it.code + '  第' + it.line + '行:' + it.column + '列')
                          .fontSize(this.fontSize - 2)
                          .fontColor(it.level === 0 ? this.c('error') : '#D69D2A')
                          .width('100%')
                        Text(it.message)
                          .fontSize(this.fontSize - 2).fontColor(this.c('text')).width('100%')
                        Text('建议: ' + it.suggestion)
                          .fontSize(this.fontSize - 3).fontColor(this.c('muted')).width('100%')
                      }
                      .width('100%')
                      .padding(6)
                      .margin({ bottom: 4 })
                      .backgroundColor(this.c('editor'))
                      .border({ width: 1, color: this.c('border') })
                      .onClick(() => this.gotoIssue(it))
                    }, (it: CheckIssue) => it.code + '-' + it.line + '-' + it.column)
                    if (this.issues.length === 0) {
                      Text('还没有检查结果。点击顶部「检查」按钮开始静态分析。')
                        .fontSize(12).fontColor(this.c('muted')).padding(8)
                    }
                  }
                  .width('100%')
                } else {
                  Text(this.output)
                    .fontSize(this.fontSize - 1)
                    .fontFamily('monospace')
                    .fontColor(this.hasError ? this.c('error') : this.c('ok'))
                    .width('100%')
                    .padding(8)
                }
              }
              .width('100%')
              .layoutWeight(1)
              .backgroundColor(this.c('preview'))
              .border({ width: 1, color: this.c('border') })
            }
            .width('100%')
            .layoutWeight(1)
          }
        }
        .layoutWeight(1)
        .padding(10)
        .backgroundColor(this.c('panel'))
        .margin({ left: 5 })
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 8, right: 8, bottom: 6 })
      .backgroundColor(this.c('page'))

      // 状态栏
      Row() {
        Text('纯本地运行 · 自动补全 · 静态检查 · 无网络')
          .fontSize(10).fontColor(this.c('muted'))
        Blank()
        if (this.runtimeMs > 0) {
          Text(this.runtimeMs + ' ms').fontSize(10).fontColor(this.c('muted')).margin({ right: 10 })
        }
        Text(this.code.split('\n').length + ' 行 / ' + this.code.length + ' 字符')
          .fontSize(10).fontColor(this.c('muted'))
        Text('  示例 ' + (this.currentExample + 1) + '/' + this.examples.length)
          .fontSize(10).fontColor(this.c('muted'))
      }
      .width('100%')
      .height(26)
      .padding({ left: 12, right: 12 })
      .backgroundColor(this.c('panel'))
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.c('page'))
  }
}
