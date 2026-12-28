/* // @mod REMOVAL START
export type Channel = 'Say' | 'Radio' | 'Me' | 'OOC' | 'Admin' | 'Pray';
*/ // @mod REMOVAL END
// @mod ADDITION START
export type Channel =
  | 'Say'
  | 'Radio'
  | 'Me'
  | 'Whis'
  | 'LOOC'
  | 'Do'
  | 'OOC'
  | 'Admin'
  | 'Pray';
// @mod ADDITION END

/**
 * ### ChannelIterator
 * Cycles a predefined list of channels,
 * skipping over blacklisted ones,
 * and providing methods to manage and query the current channel.
 */
export class ChannelIterator {
  private index: number = 0;
  /* // @mod REMOVAL START
  private readonly channels: Channel[] = ['Say', 'Radio', 'Me', 'OOC', 'Admin', 'Pray'];
  */ // @mod REMOVAL END
  // @mod ADDITION START
  private readonly channels: Channel[] = [
    'Say',
    'Radio',
    'Me',
    'Whis',
    'LOOC',
    'Do',
    'OOC',
    'Admin',
    'Pray',
  ];
  // @mod ADDITION END
  private readonly blacklist: Channel[] = ['Admin'];
  private readonly quiet: Channel[] = ['OOC', 'LOOC', 'Admin', 'Pray']; // @mod WAS: private readonly quiet: Channel[] = ['OOC', 'Admin', 'Pray'];

  public next(): Channel {
    if (this.blacklist.includes(this.channels[this.index])) {
      return this.channels[this.index];
    }

    for (let index = 1; index <= this.channels.length; index++) {
      const nextIndex = (this.index + index) % this.channels.length;
      if (!this.blacklist.includes(this.channels[nextIndex])) {
        this.index = nextIndex;
        break;
      }
    }

    return this.channels[this.index];
  }

  public set(channel: Channel): void {
    this.index = this.channels.indexOf(channel) || 0;
  }

  public current(): Channel {
    return this.channels[this.index];
  }

  public isSay(): boolean {
    return this.channels[this.index] === 'Say';
  }

  public isVisible(): boolean {
    return !this.quiet.includes(this.channels[this.index]);
  }

  public reset(): void {
    this.index = 0;
  }
}
